import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../../core/errors/api_exception.dart';
import 'dpop_store.dart';
import 'token_store.dart';

class ApiClient {
  ApiClient(this.store, {DpopStore? dpop}) : dpop = dpop ?? DpopStore() {
    final base = dotenv.env['API_URL'] ?? '';
    dio = Dio(
      BaseOptions(
        baseUrl: base,
        connectTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 45),
        receiveTimeout: const Duration(seconds: 45),
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['X-Client'] = 'mobile';
          final token = store.access;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final path = error.requestOptions.path;
          final skipped = path.contains('/auth/login') ||
              path.contains('/auth/register') ||
              path.contains('/auth/refresh');
          if (status != 401 || skipped || error.requestOptions.extra['retried'] == true) {
            handler.next(error);
            return;
          }
          if (store.refresh == null || store.refresh!.isEmpty) {
            onSessionLost?.call();
            handler.next(error);
            return;
          }
          try {
            await _refreshOnce();
            final access = store.access;
            if (access == null || access.isEmpty) {
              throw const ApiException('Sessão encerrada');
            }
            final request = error.requestOptions;
            request.extra['retried'] = true;
            request.headers['Authorization'] = 'Bearer $access';
            final clone = await dio.fetch<dynamic>(request);
            handler.resolve(clone);
          } catch (_) {
            await store.clear();
            onSessionLost?.call();
            handler.next(error);
          }
        },
      ),
    );
  }

  final TokenStore store;
  final DpopStore dpop;
  late final Dio dio;
  void Function()? onSessionLost;
  Future<void>? _refreshing;

  Future<Map<String, String>> _dpopHeaders(String method, String path) async {
    final base = dio.options.baseUrl.replaceAll(RegExp(r'/$'), '');
    final url = '$base$path';
    final proof = await dpop.proof(method: method, url: url);
    return {'X-Client': 'mobile', 'DPoP': proof};
  }

  Future<void> _refreshOnce() {
    final current = _refreshing;
    if (current != null) {
      return current;
    }
    final run = _postRefresh();
    _refreshing = run;
    return run.whenComplete(() {
      if (identical(_refreshing, run)) {
        _refreshing = null;
      }
    });
  }

  Future<void> _postRefresh() async {
    final refresh = store.refresh;
    if (refresh == null || refresh.isEmpty) {
      throw const ApiException('Sessão encerrada');
    }
    final fresh = Dio(
      BaseOptions(
        baseUrl: dio.options.baseUrl,
        connectTimeout: dio.options.connectTimeout,
        sendTimeout: dio.options.sendTimeout,
        receiveTimeout: dio.options.receiveTimeout,
      ),
    );
    final headers = await _dpopHeaders('POST', '/api/v1/auth/refresh');
    final response = await fresh.post<Map<String, dynamic>>(
      '/api/v1/auth/refresh',
      data: {'refresh_token': refresh},
      options: Options(headers: headers),
    );
    final payload = response.data?['data'];
    if (payload is! Map) {
      throw const ApiException('Resposta inválida');
    }
    final access = payload['access_token'];
    final nextRefresh = payload['refresh_token'];
    if (access is! String || access.isEmpty || nextRefresh is! String || nextRefresh.isEmpty) {
      throw const ApiException('Resposta inválida');
    }
    await store.save(access, nextRefresh);
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) {
    return _send(() => dio.get<dynamic>(path, queryParameters: query));
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {bool withDpop = false}) {
    return _send(() async {
      final options = withDpop ? Options(headers: await _dpopHeaders('POST', path)) : null;
      return dio.post<dynamic>(path, data: body, options: options);
    });
  }

  Future<Map<String, dynamic>> postFile(String path, String filename, List<int> bytes, String contentType) {
    final slash = contentType.indexOf('/');
    final type = slash < 0 ? 'image' : contentType.substring(0, slash);
    final subtype = slash < 0 ? 'jpeg' : contentType.substring(slash + 1);
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType(type, subtype)),
    });
    return _send(() => dio.post<dynamic>(path, data: form));
  }

  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) {
    return _send(() => dio.put<dynamic>(path, data: body));
  }

  Future<Map<String, dynamic>> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final response = await call();
      return _read(response);
    } on DioException catch (error) {
      throw _asApi(error);
    }
  }

  Map<String, dynamic> _read(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }
    if (body is Map && body['data'] == null && body['error'] == null) {
      return {};
    }
    throw const ApiException('Resposta inválida');
  }

  ApiException _asApi(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['error'] is Map) {
      final message = (data['error'] as Map)['message'];
      if (message is String && message.isNotEmpty) {
        return ApiException(message, statusCode: error.response?.statusCode);
      }
    }
    return ApiException('Não foi possível concluir.', statusCode: error.response?.statusCode);
  }
}
