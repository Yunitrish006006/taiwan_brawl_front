import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:taiwan_brawl/services/hive_messaging_store.dart';
import 'package:taiwan_brawl/services/messaging_core_service.dart';
import 'package:taiwan_brawl/services/messaging_runtime_bootstrap.dart';
import 'package:taiwan_brawl_messaging/taiwan_brawl_messaging.dart';

void main() {
  test('creates durable storage for a fresh installation', () async {
    final directory = await Directory.current.createTemp('messaging-test-');
    Hive.init(directory.path);
    final credentials = _MemoryCredentials();
    try {
      final runtime = await restoreMessagingRuntime(credentials);
      expect(runtime.core.storageStatus.mode, MessagingStorageMode.durable);
      expect(
        credentials.values['taiwan_brawl.messaging.key.message-events'],
        isNotNull,
      );
    } finally {
      await Hive.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'missing key does not replace the key or damage an existing box',
    () async {
      final directory = await Directory.current.createTemp('messaging-test-');
      Hive.init(directory.path);
      final originalKey = List<int>.generate(32, (index) => index);
      final box = await Hive.openBox<String>(
        HiveMessageEventStore.defaultBoxName,
        encryptionCipher: HiveAesCipher(originalKey),
      );
      await box.put('existing', 'preserved');
      await box.close();
      final credentials = _MemoryCredentials();

      try {
        final runtime = await restoreMessagingRuntime(credentials);
        expect(runtime.core.storageStatus.mode, MessagingStorageMode.degraded);
        expect(
          credentials.values['taiwan_brawl.messaging.key.message-events'],
          isNull,
        );
        final reopened = await Hive.openBox<String>(
          HiveMessageEventStore.defaultBoxName,
          encryptionCipher: HiveAesCipher(originalKey),
        );
        expect(reopened.get('existing'), 'preserved');
        await reopened.close();
      } finally {
        await Hive.close();
        await directory.delete(recursive: true);
      }
    },
  );
}

class _MemoryCredentials implements CredentialStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}
