import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class LocalPayloadKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class _SecureLocalPayloadKeyStore implements LocalPayloadKeyStore {
  _SecureLocalPayloadKeyStore() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

class LocalPayloadCipher {
  LocalPayloadCipher({LocalPayloadKeyStore? keyStore})
    : _keyStore = keyStore ?? _SecureLocalPayloadKeyStore();

  static const _keyName = 'local_payload_encryption_key_v1';
  static const _prefix = 'enc:v1:';
  static final _algorithm = AesGcm.with256bits();
  final LocalPayloadKeyStore _keyStore;

  Future<String> encrypt(String plaintext) async {
    final box = await _algorithm.encrypt(
      utf8.encode(plaintext),
      secretKey: await _secretKey(),
    );
    return '$_prefix${base64UrlEncode(box.nonce)}:${base64UrlEncode(box.cipherText)}:${base64UrlEncode(box.mac.bytes)}';
  }

  Future<String> decrypt(String value) async {
    if (!value.startsWith(_prefix)) {
      return value;
    }
    final parts = value.substring(_prefix.length).split(':');
    if (parts.length != 3) {
      throw const FormatException('Encrypted local payload is malformed.');
    }
    final box = SecretBox(
      base64Url.decode(parts[1]),
      nonce: base64Url.decode(parts[0]),
      mac: Mac(base64Url.decode(parts[2])),
    );
    final plaintext = await _algorithm.decrypt(
      box,
      secretKey: await _secretKey(),
    );
    return utf8.decode(plaintext);
  }

  bool isEncrypted(String value) => value.startsWith(_prefix);

  Future<SecretKey> _secretKey() async {
    var encoded = await _keyStore.read(_keyName);
    if (encoded == null) {
      final random = Random.secure();
      final bytes = List<int>.generate(32, (_) => random.nextInt(256));
      encoded = base64UrlEncode(bytes);
      await _keyStore.write(_keyName, encoded);
    }
    final bytes = base64Url.decode(encoded);
    if (bytes.length != 32) {
      throw const FormatException(
        'Stored local payload key has an invalid length.',
      );
    }
    return SecretKey(bytes);
  }
}
