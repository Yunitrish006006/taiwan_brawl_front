import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taiwan_brawl_game_household/household.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

class _DraftStore implements HouseholdStore {
  Household? value;
  @override
  Future<Household?> load() async => value;
  @override
  Future<void> save(Household house) async => value = house;
}

class _ShareService implements HouseholdShareService {
  HouseholdShare? value;
  @override
  Future<HouseholdShare?> load() async => value;
  @override
  Future<HouseholdShare> publish(
    Household house,
    HouseholdShare? previous,
  ) async {
    return value = HouseholdShare(
      path: Uri.parse('https://example.test/house/test'),
      revision: 1,
      household: house,
      observation: observeHousehold(house, house.createdAt),
    );
  }

  @override
  Future<void> revoke(HouseholdShare share) async => value = null;
}

class _Players extends _ShareService implements HouseholdPlayerService {
  Resident? self;
  @override
  Future<HouseholdPlayerData> loadPlayer() async => (
    home: null,
    roster: <Resident>[],
    revision: 0,
    hasPartner: true,
    members: [
      if (self != null)
        (profile: self!, self: true, canPair: false, revision: 1),
      (
        profile: const Resident('阿禾', id: 'member-2'),
        self: false,
        canPair: false,
        revision: 0,
      ),
    ],
  );
  @override
  Future<void> saveProfile(Resident profile, int revision) async {
    self = Resident.fromJson({...profile.toJson(), 'id': 'member-1'});
  }

  @override
  Future<int> savePlayer(Household home, int revision) async => revision + 1;
}

void main() {
  testWidgets(
    'saves a standalone profile and adds a friend even when pairing is unavailable',
    (tester) async {
      final players = _Players();
      final store = _DraftStore();
      await tester.pumpWidget(
        MaterialApp(
          home: HouseholdScreen(
            settings: GameUiSettings(
              locale: 'zh-Hant',
              themeId: 'test',
              themeMode: ThemeMode.light,
              activeTheme: ThemeData.light(),
              fontScale: 1,
              disableAnimations: true,
              accessibleNavigation: false,
            ),
            loadAccountPhoto: () async => base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGMIacgAAAJoAT2nFyrCAAAAAElFTkSuQmCC',
            ),
            sharing: players,
            store: store,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('我的住戶資料'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(find.byType(TextFormField).first, '小晴');
      expect(find.text('自行上傳'), findsOneWidget);
      await tester.ensureVisible(find.text('使用帳號頭貼'));
      await tester.runAsync(() async {
        await tester.tap(find.text('使用帳號頭貼'));
        for (var attempt = 0; attempt < 100; attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          if (find.text('移除照片').evaluate().isNotEmpty) break;
        }
      });
      expect(find.text('移除照片'), findsOneWidget);
      await tester.tap(find.text('儲存我的資料'));
      await tester.pumpAndSettle();
      expect(players.self?.name, '小晴');
      expect(players.self?.photo, startsWith('iVBORw0KGgo'));
      expect(store.value, isNull);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -480));
      await tester.pumpAndSettle();
      await tester.tap(find.text('建立家庭'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下一步：加入住戶'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '好友小屋');
      await tester.tap(find.text('加入我（小晴）'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('加入好友 阿禾'));
      await tester.pumpAndSettle();
      final pair = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(pair.onChanged, isNull);
      await tester.tap(find.text('儲存家庭'));
      await tester.pumpAndSettle();
      expect(store.value?.residents.map((r) => r.name), ['小晴', '阿禾']);
      expect(store.value?.partnerId, isNull);
    },
  );

  final beforeNine = DateTime.utc(2026, 11, 24, 23, 20);
  final house = Household(
    name: '窗邊小屋',
    residents: const [
      Resident('小雨', interests: ['read']),
    ],
    createdAt: beforeNine.millisecondsSinceEpoch,
  );

  test('Taiwan time drives the same real-time transitions as the server', () {
    final before = observeHousehold(house, house.createdAt);
    expect(before.current.single.activity, 'breakfast');
    expect(before.events.single.activity, 'arrive');
    final after = observeHousehold(
      house,
      beforeNine.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
    );
    expect(after.current.single.activity, 'read');
    expect(
      after.events.first.at,
      DateTime.utc(2026, 11, 24, 23, 30).millisecondsSinceEpoch,
    );
    expect(roomFor(after.current.single.activity), 1);
  });

  testWidgets('accepts host locale, dark theme, text scale and accessibility', (
    tester,
  ) async {
    final theme = ThemeData.dark();
    await tester.pumpWidget(
      MaterialApp(
        home: HouseholdScreen(
          settings: GameUiSettings(
            locale: 'en',
            themeId: 'test',
            themeMode: ThemeMode.dark,
            activeTheme: theme,
            fontScale: 1.6,
            disableAnimations: true,
            accessibleNavigation: true,
          ),
          store: _DraftStore()..value = house,
          now: () => beforeNine,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Island Household Beta'), findsOneWidget);
    expect(find.text('Study'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Edit household'), 200);
    final context = tester.element(find.text('Edit household'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(context).scale(10), 16);
    expect(MediaQuery.disableAnimationsOf(context), isTrue);
    expect(MediaQuery.accessibleNavigationOf(context), isTrue);
  });

  testWidgets(
    'creates and shares a household, then keeps the draft when sharing stops',
    (tester) async {
      final theme = ThemeData.light();
      final store = _DraftStore();
      final sharing = _ShareService();
      await tester.pumpWidget(
        MaterialApp(
          home: HouseholdScreen(
            settings: GameUiSettings(
              locale: 'zh-Hant',
              themeId: 'test',
              themeMode: ThemeMode.light,
              activeTheme: theme,
              fontScale: 1,
              disableAnimations: true,
              accessibleNavigation: false,
            ),
            store: store,
            sharing: sharing,
            now: () => beforeNine,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('建立家庭'), 200);
      await tester.tap(find.text('建立家庭'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下一步：加入住戶'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), '窗邊小屋');
      await tester.enterText(find.byType(TextFormField).at(1), '小雨');
      await tester.ensureVisible(find.text('喜歡和不喜歡'));
      await tester.tap(find.text('喜歡和不喜歡'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('看書'));
      await tester.tap(find.text('看書'));
      await tester.tap(find.text('儲存家庭'));
      await tester.pumpAndSettle();
      expect(store.value?.residents.single.interests, ['read']);
      await tester.ensureVisible(find.text('分享家庭'));
      await tester.tap(find.text('分享家庭'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('建立連結'));
      await tester.pumpAndSettle();
      expect(sharing.value?.household.name, '窗邊小屋');
      expect(find.text('https://example.test/house/test'), findsOneWidget);

      // Reopen the share from a device that has never saved this draft.
      final otherStore = _DraftStore();
      final screen = tester.widget<HouseholdScreen>(
        find.byType(HouseholdScreen),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          home: HouseholdScreen(
            settings: screen.settings,
            store: otherStore,
            sharing: sharing,
            now: screen.now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('停止分享'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('停止分享'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '停止分享'));
      await tester.pumpAndSettle();
      expect(sharing.value, isNull);
      expect(otherStore.value?.name, '窗邊小屋');
    },
  );
}
