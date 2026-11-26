import 'dart:convert';

import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:taiwan_brawl_game_household/household.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

import '../services/api_client.dart';
import '../services/auth_service.dart';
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

Widget _openHousehold(BuildContext context) {
  final user = context.watch<AuthService?>()?.user;
  final accountId = user?.id;
  final avatar = Uri.tryParse(user?.avatarUrl ?? '');
  final api = context.read<ApiClient?>();
  return HouseholdScreen(
    key: ValueKey(accountId),
    settings: GameUiSettingsScope.of(context),
    loadAccountPhoto:
        avatar != null &&
            (avatar.scheme == 'https' || avatar.scheme == 'http') &&
            avatar.host.isNotEmpty
        ? () => _accountPhoto(avatar)
        : null,
    store: HiveHouseholdStore(accountId?.toString() ?? 'guest'),
    sharing: accountId == null || api == null
        ? null
        : ApiHouseholdShare(api, accountId),
  );
}

Future<Uint8List> _accountPhoto(Uri url) async {
  final client = http.Client();
  try {
    final response = await client
        .send(http.Request('GET', url))
        .timeout(const Duration(seconds: 12));
    const limit = 8 * 1024 * 1024;
    if (response.statusCode != 200 || (response.contentLength ?? 0) > limit) {
      throw const FormatException('Invalid account photo');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 12),
    )) {
      if (bytes.length + chunk.length > limit) {
        throw const FormatException('Account photo too large');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  } finally {
    client.close();
  }
}

class HiveHouseholdStore implements HouseholdStore {
  const HiveHouseholdStore(this.owner);
  final String owner;

  Future<Box<String>> _open() => Hive.openBox<String>('household_v1');

  @override
  Future<Household?> load() async {
    final encoded = (await _open()).get(owner);
    return encoded == null
        ? null
        : Household.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
  }

  @override
  Future<void> save(Household house) async => (await _open()).put(
    owner,
    jsonEncode({
      ...house.toJson(),
      'archive': house.archive.map((r) => r.toJson()).toList(),
      'createdAt': house.createdAt,
      'since': house.since,
      'history': house.history.map((e) => e.toJson()).toList(),
      'carried': house.carried.map((e) => e.toJson()).toList(),
    }),
  );
}

class ApiHouseholdShare
    implements HouseholdShareService, HouseholdPlayerService {
  const ApiHouseholdShare(this.api, this.accountId);
  final ApiClient api;
  final int accountId;
  static const _path = '/api/household/share';

  Map<String, String> get _headers => {'X-Expected-Account-ID': '$accountId'};

  @override
  Future<HouseholdPlayerData> loadPlayer() async {
    final data = await api.getJson(
      '/api/household/player',
      extraHeaders: _headers,
    );
    return (
      home: data['home'] == null ? null : Household.fromJson(data['home']),
      hasPartner: data['hasPartner'] == true,
      members: [
        for (final m in data['members'] ?? [])
          (
            profile: Resident.fromJson(m['profile']),
            self: m['self'] == true,
            canPair: m['canPair'] == true,
            revision: (m['revision'] as int?) ?? 0,
          ),
      ],
      roster: [for (final r in data['roster']) Resident.fromJson(r)],
      revision: data['revision'] as int,
    );
  }

  @override
  Future<void> saveProfile(Resident profile, int revision) async {
    await api.putJson('/api/household/player', {
      'operation': 'profile',
      'profile': profile.toJson(),
      'revision': revision,
    }, extraHeaders: _headers);
  }

  @override
  Future<int> savePlayer(Household house, int revision) async {
    final result = await api.putJson('/api/household/player', {
      'config': house.toJson(),
      'revision': revision,
      'createdAt': house.createdAt,
    }, extraHeaders: _headers);
    return result['revision'] as int;
  }

  HouseholdShare? _decode(Map<String, dynamic> response) {
    final share = response['share'] as Map<String, dynamic>?;
    if (share == null) return null;
    final path = share['sharePath'] as String;
    if (!RegExp(r'^/house/[a-f0-9]{32}$').hasMatch(path)) {
      throw const FormatException('Invalid household viewing link');
    }
    return HouseholdShare(
      path: Uri.parse(
        api.apiBaseUrl.isEmpty ? Uri.base.origin : api.apiBaseUrl,
      ).resolve(path),
      revision: share['revision'] as int,
      household: Household.fromJson(
        share['config'] as Map<String, dynamic>,
        createdAt: share['since'] as int,
      ),
      observation: HouseholdObservation.fromJson(
        share['result'] as Map<String, dynamic>,
      ),
    );
  }

  @override
  Future<HouseholdShare?> load() async =>
      _decode(await api.getJson(_path, extraHeaders: _headers));

  @override
  Future<HouseholdShare> publish(
    Household house,
    HouseholdShare? previous,
  ) async {
    final response = await api.putJson(_path, {
      'config': house.toJson(),
      'createdAt': house.createdAt,
      'revision': previous?.revision,
      'sharePath': previous?.path.path,
    }, extraHeaders: _headers);
    return _decode(response) ?? (throw const FormatException('Missing share'));
  }

  @override
  Future<void> revoke(HouseholdShare share) async {
    final query = Uri(queryParameters: {'path': share.path.path}).query;
    await api.deleteJson('$_path?$query', extraHeaders: _headers);
  }
}
