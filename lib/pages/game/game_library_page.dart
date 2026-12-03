import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../game_modules/game_module_library_extensions.dart';
import '../../game_modules/game_module_manifest.dart';
import '../../services/game_library_controller.dart';
import '../../services/game_resource_library_service.dart';
import '../../services/locale_provider.dart';

class GameLibraryPage extends StatefulWidget {
  const GameLibraryPage({super.key});

  @override
  State<GameLibraryPage> createState() => _GameLibraryPageState();
}

class _GameLibraryPageState extends State<GameLibraryPage>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('taiwan_brawl/game_download');
  static const _modules = <String, List<String>>{
    'game.archery': ['archery'],
    'game.mini-royale': ['mini_royale'],
    'game.minesweeper': ['minesweeper'],
    'game.street-scrap': ['street_scrap', 'island_3d'],
    'game.poker-house': ['poker_house'],
    'game.household': ['household'],
  };
  final _installed = <String>{};
  final _busy = <String>{};
  final _pendingRemoval = <String>{};
  final _removed = <String>{};
  final _removalErrors = <String>{};
  Timer? _removalTimer;
  bool _checkingRemovals = false;
  bool _removalStatusLoaded = false;
  bool _initialReconciliationRequested = false;
  final _states = <String, Map<dynamic, dynamic>>{};
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_android) {
      WidgetsBinding.instance.addObserver(this);
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'state') {
          _applyState(Map<dynamic, dynamic>.from(call.arguments as Map));
        }
      });
      _restoreDownloads();
    }
  }

  Future<void> _restoreDownloads() async {
    try {
      final installed =
          await _channel.invokeListMethod<String>('installed') ?? [];
      final sessions =
          await _channel.invokeListMethod<dynamic>('sessions') ?? [];
      if (!mounted) return;
      setState(() => _installed.addAll(installed));
      for (final session in sessions) {
        _applyState(Map<dynamic, dynamic>.from(session as Map));
      }
      await _refreshRemovalStatus(reconcile: true);
    } on PlatformException catch (error) {
      debugPrint('Could not restore game downloads: $error');
    } on MissingPluginException {
      // The host may be running without Play Feature Delivery.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _android) {
      unawaited(_refreshRemovalStatus(reconcile: true));
    }
  }

  Future<void> _refreshRemovalStatus({bool reconcile = false}) async {
    if (_checkingRemovals) return;
    _checkingRemovals = true;
    try {
      final status = await _channel.invokeMapMethod<String, dynamic>(
        'removalStatus',
      );
      if (!mounted || status == null) return;
      final installed = List<String>.from(status['installed'] as List);
      final pending = List<String>.from(status['pending'] as List);
      final removed = List<String>.from(status['removed'] as List);
      setState(() {
        _removalStatusLoaded = true;
        _installed
          ..clear()
          ..addAll(installed);
        _pendingRemoval
          ..clear()
          ..addAll(pending);
        _removed
          ..clear()
          ..addAll(removed);
      });
      if (_pendingRemoval.isNotEmpty) {
        _removalTimer ??= Timer.periodic(const Duration(seconds: 5), (_) {
          unawaited(_refreshRemovalStatus());
        });
      } else {
        _removalTimer?.cancel();
        _removalTimer = null;
      }
      if (reconcile) {
        final library = context.read<GameLibraryController>();
        if (!library.isInitialized) return;
        for (final entry in _modules.entries) {
          if (!mounted) break;
          if (!library.isModuleEnabled(entry.key) &&
              !_busy.contains(entry.key) &&
              entry.value.any(
                (module) =>
                    _installed.contains(module) ||
                    const {
                      1,
                      2,
                      3,
                      4,
                      8,
                      9,
                    }.contains(_states[module]?['status']),
              ) &&
              !entry.value.any(_pendingRemoval.contains)) {
            await _requestRemoval(entry.key);
          }
        }
      }
    } on PlatformException catch (error) {
      debugPrint('Could not check game removal: $error');
    } on MissingPluginException {
      // The host may be running without Play Feature Delivery.
    } finally {
      _checkingRemovals = false;
    }
  }

  Future<void> _requestRemoval(String moduleId) async {
    if (_busy.contains(moduleId)) return;
    setState(() => _busy.add(moduleId));
    try {
      await _uninstall(moduleId);
    } on PlatformException {
      if (mounted) setState(() => _removalErrors.add(moduleId));
    } on MissingPluginException {
      if (mounted) setState(() => _removalErrors.add(moduleId));
    } finally {
      if (mounted) setState(() => _busy.remove(moduleId));
    }
  }

  void _applyState(Map<dynamic, dynamic> state) {
    if (!mounted) return;
    final modules = (state['modules'] as List).cast<String>();
    setState(() {
      for (final module in modules) {
        _states[module] = state;
        if (state['status'] == 5) _installed.add(module);
      }
    });
  }

  Future<void> _download(String moduleId) async {
    final modules = _modules[moduleId];
    if (modules == null || modules.isEmpty) return;
    setState(() {
      _installed.removeAll(modules);
      for (final module in modules) {
        _states[module] = {'status': 1, 'downloaded': 0, 'total': 0};
      }
    });
    try {
      await _channel.invokeMethod<int>('install', {'modules': modules});
      if (mounted) {
        setState(() {
          _pendingRemoval.removeAll(modules);
          _removed.removeAll(modules);
          _removalErrors.remove(moduleId);
        });
      }
      final installed =
          await _channel.invokeListMethod<String>('installed') ?? [];
      if (mounted) setState(() => _installed.addAll(installed));
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        for (final module in modules) {
          _states[module] = {'status': 6, 'error': error.code};
        }
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        for (final module in modules) {
          _states[module] = {'status': 6};
        }
      });
    }
  }

  Future<void> _uninstall(String moduleId) async {
    final modules = _modules[moduleId];
    if (modules == null) return;
    await _channel.invokeMethod<void>('uninstall', {'modules': modules});
    if (!mounted) return;
    setState(() {
      _pendingRemoval.addAll(modules);
      _removed.removeAll(modules);
      _removalErrors.remove(moduleId);
      for (final module in modules) {
        _states.remove(module);
      }
    });
    // When reconciling, the caller is already checking and will poll next.
    if (!_checkingRemovals) {
      await _refreshRemovalStatus();
    } else {
      _removalTimer ??= Timer.periodic(const Duration(seconds: 5), (_) {
        unawaited(_refreshRemovalStatus());
      });
    }
  }

  @override
  void dispose() {
    _removalTimer?.cancel();
    if (_android) {
      WidgetsBinding.instance.removeObserver(this);
      _channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<GameLibraryController>();
    if (_android && library.isInitialized && !_initialReconciliationRequested) {
      _initialReconciliationRequested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshRemovalStatus(reconcile: true));
      });
    }
    final resourceService = context.watch<GameResourceLibraryService?>();
    final t = context.watch<LocaleProvider>().translation;
    final platform = currentGamePlatform;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.text('Game Library')),
        actions: [
          IconButton(
            tooltip: t.text('Refresh game catalog'),
            onPressed: resourceService == null
                ? null
                : () async {
                    try {
                      await resourceService.refreshCatalog();
                    } on Object catch (error, stackTrace) {
                      _logGameLibraryFailure(
                        'refresh-catalog',
                        error,
                        stackTrace,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              t.text(
                                'Could not refresh the game catalog. Check your connection and try again.',
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: !library.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  t.text(
                    'Choose which games to show in your library. Enabling a game downloads it on Google Play. Optional content packs are available separately.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                if (!library.canInstallRemoteResources)
                  MaterialBanner(
                    leading: const Icon(Icons.cloud_off_outlined),
                    content: Text(
                      t.text(
                        'The saved game catalog has expired. You can still use and remove installed content; refresh the catalog before downloading or updating packs.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: resourceService == null
                            ? null
                            : () async {
                                try {
                                  await resourceService.refreshCatalog();
                                } on Object catch (error, stackTrace) {
                                  _logGameLibraryFailure(
                                    'refresh-catalog',
                                    error,
                                    stackTrace,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          t.text(
                                            'Could not refresh the game catalog. Check your connection and try again.',
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: Text(t.text('Refresh catalog')),
                      ),
                    ],
                  ),
                for (final module in library.manifests)
                  _moduleCard(
                    context,
                    library,
                    resourceService,
                    module,
                    platform,
                    t,
                  ),
              ],
            ),
    );
  }

  Widget _downloadStatus(String moduleId, Map<String, String> t) {
    final modules = _modules[moduleId]!;
    if (modules.every(_installed.contains)) {
      return ListTile(dense: true, title: Text(t.text('Downloaded')));
    }
    final state = modules
        .where((module) => !_installed.contains(module))
        .map((module) => _states[module])
        .whereType<Map<dynamic, dynamic>>()
        .firstOrNull;
    final status = state?['status'] as int?;
    if (status == null || status == 6 || status == 7) {
      return ListTile(
        dense: true,
        title: Text(
          t.text(status == null ? 'Game not downloaded' : 'Download failed'),
        ),
        trailing: TextButton(
          onPressed: () => _download(moduleId),
          child: Text(t.text(status == null ? 'Download' : 'Retry')),
        ),
      );
    }
    final downloaded = (state?['downloaded'] as num?)?.toDouble() ?? 0;
    final total = (state?['total'] as num?)?.toDouble() ?? 0;
    final progress = total > 0 ? (downloaded / total).clamp(0.0, 1.0) : null;
    final label = status == 8
        ? t.text('Confirm download on Google Play')
        : status == 4
        ? t.text('Installing')
        : t.text('Downloading');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            progress == null ? label : '$label ${(progress * 100).round()}%',
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }

  Widget _removalStatus(String moduleId, Map<String, String> t) {
    final modules = _modules[moduleId]!;
    if (_removalErrors.contains(moduleId)) {
      return ListTile(
        dense: true,
        title: Text(t.text('Could not request removal')),
        trailing: TextButton(
          onPressed: _busy.contains(moduleId)
              ? null
              : () => _requestRemoval(moduleId),
          child: Text(t.text('Retry')),
        ),
      );
    }
    if (modules.any(_pendingRemoval.contains)) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.schedule),
        title: Text(t.text('Waiting for Google Play to remove game files')),
      );
    }
    if (modules.any(_removed.contains) && !modules.any(_installed.contains)) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.check_circle_outline),
        title: Text(t.text('Game files removed')),
      );
    }
    if (_removalStatusLoaded && !modules.any(_installed.contains)) {
      return ListTile(dense: true, title: Text(t.text('Game not installed')));
    }
    return const SizedBox.shrink();
  }

  Widget _moduleCard(
    BuildContext context,
    GameLibraryController library,
    GameResourceLibraryService? resourceService,
    GameModuleManifest module,
    GamePlatform? platform,
    Map<String, String> t,
  ) {
    final supported = platform != null && module.platforms.contains(platform);
    final selected = library.isModuleEnabled(module.moduleId);
    final resources = platform == null
        ? const <GameResourceManifest>[]
        : module.resources
              .where((resource) => resource.platforms.contains(platform))
              .toList(growable: false);
    return Card(
      child: Column(
        children: [
          SwitchListTile.adaptive(
            secondary: const Icon(Icons.sports_esports_outlined),
            title: Text(t.text(module.displayName)),
            subtitle: Text(
              '${t.text(module.description)}\n'
              '${t.text('Version')}: ${module.packageVersion} · '
              '${resources.length} ${t.text('optional resource packs')}'
              '${supported ? '' : '\n${t.text('Unavailable on this platform')}'}',
            ),
            value: selected,
            onChanged:
                !_busy.contains(module.moduleId) && (selected || supported)
                ? (enabled) async {
                    if (enabled && !supported) return;
                    setState(() => _busy.add(module.moduleId));
                    try {
                      await library.setModuleEnabled(module.moduleId, enabled);
                      if (_android && enabled) {
                        await _download(module.moduleId);
                      } else if (_android &&
                          _modules.containsKey(module.moduleId)) {
                        try {
                          await _uninstall(module.moduleId);
                        } on Object {
                          await library.setModuleEnabled(module.moduleId, true);
                          rethrow;
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                t.text(
                                  'Google Play will remove the game files in the background.',
                                ),
                              ),
                            ),
                          );
                        }
                      }
                    } on Object catch (error, stackTrace) {
                      _logGameLibraryFailure(
                        'toggle-module:${module.moduleId}',
                        error,
                        stackTrace,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              t.text(
                                'Could not update the game library. Please try again.',
                              ),
                            ),
                          ),
                        );
                      }
                    } finally {
                      if (mounted) {
                        setState(() => _busy.remove(module.moduleId));
                      }
                    }
                  }
                : null,
          ),
          if (_android && selected && _modules.containsKey(module.moduleId))
            _downloadStatus(module.moduleId, t),
          if (_android && !selected && _modules.containsKey(module.moduleId))
            _removalStatus(module.moduleId, t),
          if (supported &&
              gameModuleLibraryExtensions.containsKey(module.moduleId))
            gameModuleLibraryExtensions[module.moduleId]!(context),
          for (final resource in resources)
            ListTile(
              dense: true,
              leading: const Icon(Icons.download_for_offline_outlined),
              title: Text(
                t.text(resource.displayNameKey ?? resource.resourceId),
              ),
              subtitle: _resourceSubtitle(
                library,
                module.moduleId,
                resource,
                t,
              ),
              trailing: _resourceAction(
                context,
                library,
                resourceService,
                module.moduleId,
                resource,
                t,
              ),
            ),
        ],
      ),
    );
  }

  Widget _resourceSubtitle(
    GameLibraryController library,
    String moduleId,
    GameResourceManifest resource,
    Map<String, String> t,
  ) {
    final record = library.resourceRecord(moduleId, resource.resourceId);
    final description = resource.descriptionKey == null
        ? null
        : t.text(resource.descriptionKey!);
    final kindLabel = switch (resource.kind) {
      GameResourceKind.gameplayData => t.text('Gameplay content'),
      GameResourceKind.presentation => t.text('Visual assets'),
      GameResourceKind.localization => t.text('Language pack'),
    };
    final impactLabel = t.text(
      resource.affectsGameplay ? 'Affects gameplay' : 'Visuals only',
    );
    final metadata = <String>[
      kindLabel,
      'v${resource.version}',
      impactLabel,
      '${t.text('Package size')}: ${_formatPackageSize(resource.byteLength, t)}',
    ];
    final isInstalled = record?.status == GameResourceInstallStatus.installed;
    if (library.isResourceUpdateAvailable(moduleId, resource)) {
      metadata.add(
        '${t.text('Update available')}: ${record!.version} → ${resource.version}',
      );
    } else if (record != null) {
      metadata.add(t.text('resource.status.${record.status.name}'));
    } else {
      metadata.add(t.text('Not installed'));
    }
    if (!isInstalled && resource.downloadUrl == null) {
      metadata.add(
        t.text('Download unavailable: signed package not published'),
      );
    }
    return Text([?description, metadata.join(' · ')].join('\n'));
  }

  Widget? _resourceAction(
    BuildContext context,
    GameLibraryController library,
    GameResourceLibraryService? service,
    String moduleId,
    GameResourceManifest resource,
    Map<String, String> t,
  ) {
    final record = library.resourceRecord(moduleId, resource.resourceId);
    final installed = record?.status == GameResourceInstallStatus.installed;
    final updateAvailable = library.isResourceUpdateAvailable(
      moduleId,
      resource,
    );
    final removing = record?.status == GameResourceInstallStatus.removing;
    if (service == null) return null;
    if (updateAvailable) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Update resource',
            onPressed:
                resource.downloadUrl == null ||
                    !library.canInstallRemoteResources
                ? null
                : () => _runResourceAction(
                    context,
                    () => service.install(moduleId, resource.resourceId),
                    t: t,
                    operationLabel: '$moduleId/${resource.resourceId}',
                  ),
            icon: const Icon(Icons.system_update_alt),
          ),
          IconButton(
            tooltip: 'Remove download',
            onPressed: () => _runResourceAction(
              context,
              () => service.remove(moduleId, resource.resourceId),
              t: t,
              operationLabel: '$moduleId/${resource.resourceId}',
            ),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      );
    }
    return IconButton(
      tooltip: installed
          ? 'Remove download'
          : removing
          ? 'Retry resource removal'
          : resource.downloadUrl == null
          ? 'Download unavailable: signed package not published'
          : 'Download resource',
      onPressed:
          installed ||
              removing ||
              (resource.downloadUrl != null &&
                  library.canInstallRemoteResources)
          ? () => _runResourceAction(
              context,
              () => installed || removing
                  ? service.remove(moduleId, resource.resourceId)
                  : service.install(moduleId, resource.resourceId),
              t: t,
              operationLabel: '$moduleId/${resource.resourceId}',
            )
          : null,
      icon: Icon(installed || removing ? Icons.delete_outline : Icons.download),
    );
  }

  Future<void> _runResourceAction(
    BuildContext context,
    Future<void> Function() action, {
    required Map<String, String> t,
    String? operationLabel,
  }) async {
    try {
      await action();
    } on Object catch (error, stackTrace) {
      _logGameLibraryFailure(
        'resource:${operationLabel ?? 'unknown'}',
        error,
        stackTrace,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t.text(
                'Resource action failed. Reload the app, refresh the game catalog, then try again.',
              ),
            ),
          ),
        );
      }
    }
  }
}

void _logGameLibraryFailure(
  String operation,
  Object error,
  StackTrace stackTrace,
) {
  if (!kDebugMode) return;
  debugPrint('Game library operation failed ($operation): $error\n$stackTrace');
}

String _formatPackageSize(int? byteLength, Map<String, String> t) {
  if (byteLength == null || byteLength < 0) {
    return t.text('Not specified');
  }
  if (byteLength < 1000) return '$byteLength B';

  const units = ['KB', 'MB', 'GB', 'TB'];
  var size = byteLength / 1000;
  var unitIndex = 0;
  while (size >= 1000 && unitIndex < units.length - 1) {
    size /= 1000;
    unitIndex++;
  }
  final precision = size < 10 ? 1 : 0;
  final formatted = size.toStringAsFixed(precision);
  final trimmed = formatted.endsWith('.0')
      ? formatted.substring(0, formatted.length - 2)
      : formatted;
  return '$trimmed ${units[unitIndex]}';
}
