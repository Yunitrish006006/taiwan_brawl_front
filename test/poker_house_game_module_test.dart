import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taiwan_brawl/game_modules/game_module_home_entries.dart';
import 'package:taiwan_brawl/game_modules/game_module_routes.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

void main() {
  testWidgets('Home route plays and restarts using host display settings', (
    tester,
  ) async {
    final entry = gameModuleHomeEntries.singleWhere(
      (e) => e.moduleId == 'game.poker-house',
    );
    expect(entry.titleResolver!('zh-Hant'), '島嶼撲克屋');
    final theme = ThemeData.dark();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: GameUiSettingsScope(
            settings: GameUiSettings(
              locale: 'en',
              themeId: 'test',
              themeMode: ThemeMode.dark,
              activeTheme: theme,
              fontScale: 1.5,
              disableAnimations: true,
              accessibleNavigation: true,
            ),
            child: Builder(builder: gameModuleRoutes[entry.routeName]!),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Your hand'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(context).scale(10), 15);
    for (var i = 0; find.text('Play again').evaluate().isEmpty; i++) {
      expect(i, lessThan(200));
      final win = find.byType(FilledButton);
      final action = win.evaluate().isNotEmpty
          ? win.first
          : find.byType(OutlinedButton).first;
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }
    final replay = find.widgetWithText(FilledButton, 'Play again');
    await tester.scrollUntilVisible(replay.hitTestable(), 150);
    await tester.pumpAndSettle();
    await tester.tap(replay.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Choose a card to discard'), findsOneWidget);
  });
}
