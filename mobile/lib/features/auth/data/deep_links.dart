import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

/// Deep links do app (ex.: e-mail de redefinição de senha).
///
/// Formato: `sistemaponto://app/reset-password?token=...`
class DeepLinks {
  DeepLinks._();

  static final AppLinks _links = AppLinks();
  static StreamSubscription<Uri>? _sub;

  static Future<void> bind(GoRouter router) async {
    await _sub?.cancel();
    _sub = _links.uriLinkStream.listen(
      (uri) => _open(router, uri),
      onError: (Object error, StackTrace stack) {
        if (kDebugMode) {
          debugPrint('deep link stream: $error');
        }
      },
    );
    final initial = await _links.getInitialLink();
    if (initial != null) {
      _open(router, initial);
    }
  }

  static void dispose() {
    unawaited(_sub?.cancel());
    _sub = null;
  }

  static void _open(GoRouter router, Uri uri) {
    final target = mapUri(uri);
    if (target == null) {
      return;
    }
    router.go(target);
  }

  /// Converte o URI do sistema na rota interna do go_router.
  static String? mapUri(Uri uri) {
    final path = uri.path.isEmpty ? '/${uri.host}' : uri.path;
    final normalized = path.startsWith('/') ? path : '/$path';
    if (normalized != '/reset-password') {
      return null;
    }
    final token = uri.queryParameters['token']?.trim() ?? '';
    if (token.isEmpty) {
      return '/reset-password';
    }
    return Uri(
      path: '/reset-password',
      queryParameters: {'token': token},
    ).toString();
  }
}
