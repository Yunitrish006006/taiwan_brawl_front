import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'mini_royale_game_pages.dart' deferred as game;

import 'package:taiwan_brawl_game_mini_royale/mini_royale_host.dart'
    as mini_royale;

import '../pages/game/game_library_page.dart';
import '../services/auth_service.dart';
import '../services/game_library_controller.dart';
import 'mini_royale_platform_adapters.dart';
import 'deferred_game_module_page.dart';

const miniRoyaleGameModuleRouteBuilders = <String, WidgetBuilder>{
  '/royale-deck': _royaleDeckRoute,
  '/royale-lobby': _royaleLobbyRoute,
};

Widget _royaleDeckRoute(BuildContext context) {
  if (!context.read<GameLibraryController>().isModuleEnabled(
    'game.mini-royale',
  )) {
    return const GameLibraryPage();
  }
  return Provider<mini_royale.MiniRoyalePlayerDataRepository>(
    create: (_) => mini_royale.MiniRoyalePlayerDataRepository(
      backend: HiveMiniRoyalePlayerDataBackend(),
    ),
    child: DeferredGameModulePage(
      onDemand: true,
      loadLibrary: game.loadLibrary,
      builder: (pageContext) => game.RoyaleDeckPage(
        profileId: pageContext.read<AuthService>().user?.id.toString(),
      ),
    ),
  );
}

Widget _royaleLobbyRoute(BuildContext context) {
  if (!context.read<GameLibraryController>().isModuleEnabled(
    'game.mini-royale',
  )) {
    return const GameLibraryPage();
  }
  return DeferredGameModulePage(
    onDemand: true,
    loadLibrary: game.loadLibrary,
    builder: (pageContext) {
      final args =
          ModalRoute.of(pageContext)?.settings.arguments
              as Map<String, dynamic>?;
      return game.RoyaleLobbyPage(
        initialHeroId: args?['heroId'] as String?,
        initialHeroName: args?['heroName'] as String?,
      );
    },
  );
}
