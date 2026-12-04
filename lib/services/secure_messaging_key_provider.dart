import 'dart:convert';
import 'dart:math';

import 'package:taiwan_brawl_messaging/taiwan_brawl_messaging.dart';

/// Loads or creates a 256-bit key without exposing key persistence to feature
/// code. The returned key can be injected into [HiveMessageEventStore].
class SecureMessagingKeyProvider implements EncryptionKeyProvider {
  SecureMessagingKeyProvider({
    required CredentialStore credentials,
    this.keyPrefix = 'taiwan_brawl.messaging.key.',
  }) : _credentials = credentials;

  final CredentialStore _credentials;
  final String keyPrefix;

  @override
  Future<List<int>> loadOrCreate(
    String purpose, {
    bool allowCreate = true,
  }) async {
    final storageKey = '$keyPrefix$purpose';
    final encoded = await _credentials.read(storageKey);
    if (encoded != null) {
      try {
        final decoded = base64Url.decode(encoded);
        if (decoded.length == 32) return decoded;
      } on FormatException catch (_) {
        throw const FormatException('Stored messaging key is invalid');
      }
      throw const FormatException('Stored messaging key is invalid');
    }

    if (!allowCreate) {
      throw StateError('Messaging key is missing for an existing store');
    }
    final key = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    await _credentials.write(storageKey, base64UrlEncode(key));
    return key;
  }
}
