import 'package:flutter/material.dart';
import 'package:taiwan_brawl_game_poker_house/poker_house_labels.dart';
import 'package:taiwan_brawl_game_poker_house/poker_house.dart'
    deferred as game;

import 'deferred_game_module_page.dart';

import 'package:user_ui_settings/user_ui_settings.dart';

import 'game_module_home_entry.dart';
import 'game_module_manifest.dart';
import 'game_module_registration.dart';

const pokerHouseGameModuleId = 'game.poker-house';

final pokerHouseGameRegistration = GameModuleRegistration(
  manifest: GameModuleManifest(
    moduleId: pokerHouseGameModuleId,
    displayName: '島嶼撲克屋',
    description: '摸一張、打一張，搶先湊齊團體或三條。',
    packageVersion: '0.1.0',
    minimumShellVersion: '0.132.0',
    dataSchemaVersion: 1,
    platforms: allGamePlatforms,
    supportedResourceSchemas: const {},
    resources: const [],
  ),
  routes: const {'/poker-house': _pokerHouseRoute},
  homeEntries: const [
    GameModuleHomeEntry(
      moduleId: pokerHouseGameModuleId,
      titleKey: '島嶼撲克屋',
      descriptionKey: '摸一張、打一張，搶先湊齊團體或三條。',
      tag: 'SOLO',
      icon: Icons.style,
      accentColor: Color(0xFFE6BE5B),
      routeName: '/poker-house',
      titleResolver: pokerTitle,
      descriptionResolver: pokerDescription,
    ),
  ],
);

Widget _pokerHouseRoute(BuildContext context) => DeferredGameModulePage(
  onDemand: true,
  loadLibrary: game.loadLibrary,
  builder: (context) =>
      game.PokerHouse(settings: GameUiSettingsScope.of(context)),
);
