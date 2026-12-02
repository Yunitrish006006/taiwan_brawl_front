import 'package:flutter/material.dart';
import 'package:taiwan_brawl_game_household/household_labels.dart';

import 'deferred_game_module_page.dart';
import 'household_game_page.dart' deferred as game;
import 'game_module_home_entry.dart';
import 'game_module_manifest.dart';
import 'game_module_registration.dart';

const householdModuleId = 'game.household';
const _route = '/island-household';

final householdGameRegistration = GameModuleRegistration(
  manifest: GameModuleManifest(
    moduleId: householdModuleId,
    displayName: '島嶼小屋 Beta',
    description: '決定誰住進小屋，看看大家此刻在做什麼。',
    packageVersion: '0.1.0',
    minimumShellVersion: '0.132.0',
    dataSchemaVersion: 1,
    platforms: allGamePlatforms,
    supportedResourceSchemas: const {},
    resources: const [],
  ),
  routes: const {_route: _openHousehold},
  homeEntries: const [
    GameModuleHomeEntry(
      moduleId: householdModuleId,
      titleKey: '島嶼小屋 Beta',
      descriptionKey: '決定誰住進小屋，看看大家此刻在做什麼。',
      tag: 'BETA',
      icon: Icons.cottage_outlined,
      accentColor: Color(0xff567f6b),
      routeName: _route,
      titleResolver: householdTitle,
      descriptionResolver: householdDescription,
    ),
  ],
);

Widget _openHousehold(BuildContext context) => DeferredGameModulePage(
  onDemand: true,
  loadLibrary: game.loadLibrary,
  builder: (context) => game.buildHousehold(context),
);
