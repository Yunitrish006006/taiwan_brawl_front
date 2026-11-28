import 'package:flutter/widgets.dart';
import 'package:taiwan_brawl_minesweeper/taiwan_brawl_minesweeper_flutter.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

Widget buildMinesweeperPage(BuildContext context) =>
    MinesweeperHome(settings: GameUiSettingsScope.of(context));
