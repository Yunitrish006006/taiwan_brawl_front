import 'package:flutter/material.dart';

import '../services/messaging_core_service.dart';

/// Makes a non-durable messaging runtime visible instead of silently letting
/// the user assume that messages will survive an app restart.
class MessagingStorageStatusBanner extends StatelessWidget {
  const MessagingStorageStatusBanner({super.key, required this.status});

  final MessagingStorageStatus status;

  @override
  Widget build(BuildContext context) {
    if (status.mode != MessagingStorageMode.degraded) {
      return const SizedBox.shrink();
    }

    return MaterialBanner(
      leading: const Icon(Icons.warning_amber_rounded),
      content: const Text(
        '本機加密儲存無法讀取，訊息目前只保存在暫存記憶體中。'
        '請先不要重啟 App 或清除資料，並聯絡支援人員。',
      ),
      actions: const [SizedBox.shrink()],
    );
  }
}
