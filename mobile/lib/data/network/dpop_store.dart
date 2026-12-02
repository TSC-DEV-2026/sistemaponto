import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';
import 'package:uuid/uuid.dart';

class DpopStore {
  DpopStore({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  static const _dKey = 'dpop_d';
  static const _xKey = 'dpop_x';
  static const _yKey = 'dpop_y';

  final FlutterSecureStorage _storage;
  ECPrivateKey? _private;
  ECPublicKey? _public;

  Future<void> ensureKeys() async {
    if (_private != null && _public != null) {
      return;
    }
    final d = await _storage.read(key: _dKey);
    final x = await _storage.read(key: _xKey);
    final y = await _storage.read(key: _yKey);
    if (d != null && x != null && y != null) {
      final params = ECDomainParameters('prime256v1');
      _private = ECPrivateKey(_decodeInt(d), params);
      _public = ECPublicKey(
        params.curve.createPoint(_decodeInt(x), _decodeInt(y)),
        params,
      );
      return;
    }
    final keyPair = _generate();
    _private = keyPair.privateKey as ECPrivateKey;
    _public = keyPair.publicKey as ECPublicKey;
    await _storage.write(key: _dKey, value: _encodeInt(_private!.d!));
    await _storage.write(key: _xKey, value: _encodeInt(_public!.Q!.x!.toBigInteger()!));
    await _storage.write(key: _yKey, value: _encodeInt(_public!.Q!.y!.toBigInteger()!));
  }

  Future<String> proof({required String method, required String url}) async {
    await ensureKeys();
    final header = {
      'typ': 'dpop+jwt',
      'alg': 'ES256',
      'jwk': {
        'kty': 'EC',
        'crv': 'P-256',
        'x': _b64(_bigToBytes(_public!.Q!.x!.toBigInteger()!)),
        'y': _b64(_bigToBytes(_public!.Q!.y!.toBigInteger()!)),
      },
    };
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final payload = {
      'htm': method.toUpperCase(),
      'htu': url.split('?').first,
      'iat': now,
      'jti': const Uuid().v4(),
    };
    final encodedHeader = _b64(utf8.encode(jsonEncode(header)));
    final encodedPayload = _b64(utf8.encode(jsonEncode(payload)));
    final signingInput = Uint8List.fromList(utf8.encode('$encodedHeader.$encodedPayload'));
    final signer = Signer('SHA-256/ECDSA')
      ..init(
        true,
        ParametersWithRandom(PrivateKeyParameter<ECPrivateKey>(_private!), _random()),
      );
    final sig = signer.generateSignature(signingInput) as ECSignature;
    final raw = Uint8List.fromList([
      ..._pad32(_bigToBytes(sig.r)),
      ..._pad32(_bigToBytes(sig.s)),
    ]);
    return '$encodedHeader.$encodedPayload.${_b64(raw)}';
  }

  Future<void> clear() async {
    _private = null;
    _public = null;
    await _storage.delete(key: _dKey);
    await _storage.delete(key: _xKey);
    await _storage.delete(key: _yKey);
  }

  AsymmetricKeyPair<PublicKey, PrivateKey> _generate() {
    final generator = ECKeyGenerator()
      ..init(ParametersWithRandom(ECKeyGeneratorParameters(ECDomainParameters('prime256v1')), _random()));
    return generator.generateKeyPair();
  }

  FortunaRandom _random() {
    final secure = FortunaRandom();
    final seed = Uint8List.fromList(List<int>.generate(32, (_) => Random.secure().nextInt(256)));
    secure.seed(KeyParameter(seed));
    return secure;
  }

  static String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  static String _encodeInt(BigInt value) => _b64(_bigToBytes(value));

  static BigInt _decodeInt(String raw) {
    var input = raw.replaceAll('-', '+').replaceAll('_', '/');
    while (input.length % 4 != 0) {
      input += '=';
    }
    return _bytesToBig(base64.decode(input));
  }

  static Uint8List _bigToBytes(BigInt value) {
    var hex = value.toRadixString(16);
    if (hex.length.isOdd) {
      hex = '0$hex';
    }
    return Uint8List.fromList([
      for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
    ]);
  }

  static BigInt _bytesToBig(List<int> bytes) {
    return BigInt.parse(bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(), radix: 16);
  }

  static Uint8List _pad32(Uint8List bytes) {
    if (bytes.length == 32) {
      return bytes;
    }
    if (bytes.length > 32) {
      return bytes.sublist(bytes.length - 32);
    }
    return Uint8List(32)..setRange(32 - bytes.length, 32, bytes);
  }
}
