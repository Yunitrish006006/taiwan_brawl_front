import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taiwan_brawl/constants/locale_catalog.dart';
import 'package:taiwan_brawl/game_modules/deferred_game_module_page.dart';
import 'package:user_ui_settings/user_ui_settings.dart';
import 'package:taiwan_brawl/game_modules/bundled_game_catalog.dart';
import 'package:taiwan_brawl/game_modules/game_module_home_entries.dart';
import 'package:taiwan_brawl/game_modules/game_module_routes.dart';
import 'package:taiwan_brawl/game_modules/minesweeper_game_registration.dart';

void main() {
  test('minesweeper is present in the host catalog and Home registry', () {
    final manifest = bundledGameCatalog[minesweeperGameModuleId];
    expect(manifest, isNotNull);
    expect(manifest!.displayName, '踩地雷');
    expect(manifest.packageVersion, '0.1.0');
    final entry = gameModuleHomeEntries.firstWhere(
      (item) => item.moduleId == minesweeperGameModuleId,
    );
    expect(entry.titleResolver?.call('en'), 'Minesweeper');
    expect(
      entry.descriptionResolver?.call('en'),
      'Choose a board size and find all the mines.',
    );
    expect(gameModuleRoutes.containsKey('/minesweeper'), isTrue);
  });

  testWidgets(
    'failed on-demand load can be retried without building the game early',
    (tester) async {
      final attempts = <Completer<void>>[];
      var builds = 0;
      final theme = ThemeData.dark();
      await tester.pumpWidget(
        _host(
          theme,
          'zh-Hant',
          DeferredGameModulePage(
            onDemand: true,
            loadLibrary: () {
              final attempt = Completer<void>();
              attempts.add(attempt);
              return attempt.future;
            },
            builder: (_) {
              builds++;
              return const Text('Ready');
            },
          ),
        ),
      );
      expect(find.text('正在載入遊戲…'), findsOneWidget);
      expect(attempts, hasLength(1));
      attempts.single.completeError(StateError('download interrupted'));
      await tester.pumpAndSettle();
      expect(find.text('無法開啟遊戲，請確認網路連線後重試。'), findsOneWidget);
      expect(builds, 0);
      await tester.tap(find.text('重試'));
      await tester.pump();
      expect(attempts, hasLength(2));
      expect(builds, 0);
      attempts.last.complete();
      await tester.pumpAndSettle();
      expect(find.text('Ready'), findsOneWidget);
      expect(builds, greaterThan(0));
    },
  );

  testWidgets(
    'loaded Minesweeper exposes both modes with host display settings',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final theme = ThemeData.dark();
      await tester.pumpWidget(
        _host(theme, 'en', Builder(builder: gameModuleRoutes['/minesweeper']!)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Classic'), findsOneWidget);
      expect(find.text('Miner mode'), findsOneWidget);
      final context = tester.element(find.text('Choose a board size to start'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(MediaQuery.textScalerOf(context).scale(10), 12.5);
    },
  );
}

Widget _host(ThemeData theme, String locale, Widget child) => MaterialApp(
  home: MediaQuery(
    data: const MediaQueryData(textScaler: TextScaler.linear(1.25)),
    child: GameUiSettingsScope(
      settings: GameUiSettings(
        locale: locale,
        themeId: 'host',
        themeMode: ThemeMode.dark,
        activeTheme: theme,
        fontScale: 1.25,
        disableAnimations: true,
        accessibleNavigation: true,
        translations: translationForLocale(locale),
      ),
      child: child,
    ),
  ),
);
