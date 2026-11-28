import 'package:flutter/material.dart';
// Import only the catalog copy so the game implementation stays in its loading unit.
// ignore: implementation_imports
import 'package:taiwan_brawl_minesweeper/src/minesweeper_localizations.dart';
import 'deferred_game_module_page.dart';
import 'minesweeper_game_page.dart' deferred as game;

import 'game_module_home_entry.dart';
import 'game_module_manifest.dart';
import 'game_module_registration.dart';

const minesweeperGameModuleId = 'game.minesweeper';

String _minesweeperTitle(String locale) =>
    MinesweeperLocalizations(locale).text('minesweeper.title', 'Minesweeper');

String _minesweeperDescription(String locale) =>
    MinesweeperLocalizations(locale).text(
      'minesweeper.description',
      'Choose a board size and find all the mines.',
    );

final minesweeperGameRegistration = GameModuleRegistration(
  manifest: GameModuleManifest(
    moduleId: minesweeperGameModuleId,
    displayName: '踩地雷',
    description: '在固定格子大小的棋盤中找出所有地雷。',
    packageVersion: '0.1.0',
    minimumShellVersion: '0.132.0',
    dataSchemaVersion: 1,
    platforms: allGamePlatforms,
    supportedResourceSchemas: const {},
    resources: const [],
  ),
  routes: const {'/minesweeper': _minesweeperRoute},
  homeEntries: const [
    GameModuleHomeEntry(
      moduleId: minesweeperGameModuleId,
      titleKey: '踩地雷',
      descriptionKey: '選擇棋盤尺寸，找出所有地雷。',
      tag: 'SOLO',
      icon: Icons.grid_3x3,
      accentColor: Color(0xFFE6BE5B),
      routeName: '/minesweeper',
      titleResolver: _minesweeperTitle,
      descriptionResolver: _minesweeperDescription,
    ),
  ],
);

Widget _minesweeperRoute(BuildContext context) => DeferredGameModulePage(
  onDemand: true,
  loadLibrary: game.loadLibrary,
  builder: (context) => game.buildMinesweeperPage(context),
);
