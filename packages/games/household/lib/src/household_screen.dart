import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'layouts.dart';
import 'profile_catalog.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:user_ui_settings/user_ui_settings.dart';

import 'household_model.dart';
part 'resident_details.dart';

String householdTitle(String locale) => locale.toLowerCase().startsWith('en')
    ? 'Island Household Beta'
    : '島嶼小屋 Beta';

String householdDescription(String locale) =>
    locale.toLowerCase().startsWith('en')
    ? 'Set up a home and see what everyone is doing in real time.'
    : '決定誰住進小屋，看看大家此刻在做什麼。';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({
    super.key,
    required this.settings,
    required this.store,
    this.sharing,
    this.loadAccountPhoto,
    this.now = DateTime.now,
  });

  final GameUiSettings settings;
  final HouseholdStore store;
  final HouseholdShareService? sharing;
  final Future<Uint8List> Function()? loadAccountPhoto;
  final DateTime Function() now;

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen>
    with WidgetsBindingObserver {
  Household? _house;
  HouseholdShare? _share;
  Timer? _timer;
  bool _loading = true;
  bool _busy = false;
  bool _refreshing = false;
  bool _shareKnown = false;
  bool _storeFailed = false;
  int _shareGeneration = 0;
  int? _lastRefreshMinute;

  bool get _en => widget.settings.locale.toLowerCase().startsWith('en');
  String t(String zh, String en) => _en ? en : zh;
  int get _now => widget.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  void _tick() {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    setState(() {});
    final minute = _now ~/ Duration.millisecondsPerMinute;
    if (widget.sharing != null &&
        (_share != null || !_shareKnown) &&
        !_busy &&
        _lastRefreshMinute != minute) {
      unawaited(_refreshShare());
    }
  }

  Future<void> _load() async {
    try {
      _house = await widget.store.load();
      final service = widget.sharing;
      if (service is HouseholdPlayerService) {
        try {
          final state = await (service as HouseholdPlayerService).loadPlayer();
          if (state.home != null &&
              jsonEncode(state.home!.toJson()) !=
                  jsonEncode(_house?.toJson())) {
            _house = state.home;
          }
        } catch (_) {
          /* The cached home remains available offline. */
        }
      }
      _storeFailed = false;
    } on Object {
      _storeFailed = true;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    await _refreshShare();
  }

  Future<void> _refreshShare() async {
    final sharing = widget.sharing;
    if (sharing == null || _refreshing) return;
    _refreshing = true;
    _lastRefreshMinute = _now ~/ Duration.millisecondsPerMinute;
    final generation = _shareGeneration;
    try {
      final share = await sharing.load();
      if (!mounted || _busy || generation != _shareGeneration) return;
      setState(() {
        _share = share;
        _shareKnown = true;
        if (!_loading && !_storeFailed) _house ??= share?.household;
      });
    } on Object {
      if (mounted && generation == _shareGeneration) {
        setState(() => _shareKnown = false);
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _editProfile() async {
    final service = widget.sharing as HouseholdPlayerService;
    setState(() => _busy = true);
    try {
      final data = await service.loadPlayer();
      final self = data.members.where((m) => m.self).firstOrNull;
      if (!mounted) return;
      final edited = await showDialog<Household>(
        context: context,
        builder: (_) => _HouseholdEditor(
          loadAccountPhoto: widget.loadAccountPhoto,
          profileOnly: true,
          roster: data.roster,
          initial: self == null
              ? null
              : Household(name: '', residents: [self.profile], createdAt: _now),
          now: _now,
          english: _en,
        ),
      );
      if (edited == null) return;
      await service.saveProfile(edited.residents.single, self?.revision ?? 0);
      if (mounted) {
        _message(
          t(
            '已儲存，好友建立家庭時可以選你入住。',
            'Saved. Friends can now add you to their home.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _message(t('住戶資料儲存失敗，請重新開啟後再試。', 'Reopen your profile and try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final service = widget.sharing;
    var roster = <Resident>[...?_house?.archive];
    var initial = _house;
    var revision = 0;
    var members = <HouseholdMember>[];
    var hasPartner = false;
    if (service is HouseholdPlayerService) {
      setState(() => _busy = true);
      try {
        final state = await (service as HouseholdPlayerService).loadPlayer();
        revision = state.revision;
        roster = state.roster;
        members = state.members;
        hasPartner = state.hasPartner;
        if (state.home != null &&
            jsonEncode(state.home!.toJson()) != jsonEncode(initial?.toJson())) {
          initial = state.home;
        }
      } catch (_) {
        if (mounted) {
          _message(
            t(
              '讀取角色資料庫失敗，請重新連線再編輯。',
              'Reconnect to edit your character library.',
            ),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
    if (!mounted) return;
    final edited = await showDialog<Household>(
      context: context,
      builder: (context) => _HouseholdEditor(
        loadAccountPhoto: widget.loadAccountPhoto,
        roster: roster,
        members: members,
        hasPartner: hasPartner,
        initial: initial,
        now: _now,
        english: _en,
      ),
    );
    if (!mounted || edited == null) return;
    _shareGeneration++;
    setState(() => _busy = true);
    try {
      if (service is HouseholdPlayerService) {
        await (service as HouseholdPlayerService).savePlayer(edited, revision);
      }
      await widget.store.save(edited);
      if (mounted) setState(() => _house = edited);
      final previous = _share;
      if (previous != null) {
        final share = await widget.sharing!.publish(edited, previous);
        if (mounted) setState(() => _share = share);
      }
    } on Object {
      if (mounted) {
        _message(
          identical(_house, edited)
              ? t(
                  '已儲存到此裝置。分享頁更新失敗，可以重試。',
                  'Saved on this device. Retry updating the shared page.',
                )
              : t('家庭儲存失敗，請重試。', 'Could not save the household. Try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirmShare(Household house) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('分享「${house.name}」？', 'Share “${house.name}”?')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(
                    '持有連結的人可以看到房屋、以下住戶的照片和喜好，以及近期活動。分享開始後，住戶的變更也會同步到此連結。',
                    'Anyone with the link can see the rooms, the residents’ photos and interests, and recent activity. Future edits will sync to the same link.',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (index, resident) in house.residents.indexed)
                      Chip(
                        avatar: _Portrait(resident, index, radius: 13),
                        label: Text(resident.name),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('取消', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('建立連結', 'Create link')),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _publish() async {
    final house = _house;
    final sharing = widget.sharing;
    if (house == null || sharing == null) return;
    if (!_shareKnown) {
      await _refreshShare();
      if (!mounted) return;
      if (!_shareKnown) {
        _message(t('暫時無法連線，請重試。', 'The server is unavailable. Try again.'));
        return;
      }
    }
    if (_share == null && !await _confirmShare(house)) return;
    if (!mounted) return;
    _shareGeneration++;
    setState(() => _busy = true);
    try {
      final share = await sharing.publish(house, _share);
      if (mounted) setState(() => _share = share);
    } on Object {
      if (mounted) {
        _message(
          t('分享未更新，請重新整理分享狀態後重試。', 'Refresh the sharing status and try again.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_refreshShare());
      }
    }
  }

  Future<void> _revoke() async {
    final share = _share;
    if (share == null || _storeFailed) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('停止分享？', 'Stop sharing?')),
        content: Text(
          t('原連結將立即失效。', 'The current link will expire immediately.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('取消', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('停止分享', 'Stop sharing')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    _shareGeneration++;
    setState(() => _busy = true);
    try {
      // A second device may have restored the draft from the live share.
      await widget.store.save(_house ?? share.household);
      await widget.sharing!.revoke(share);
      if (mounted) {
        setState(() {
          _share = null;
          _storeFailed = false;
        });
      }
    } on Object {
      if (mounted) {
        _message(t('無法停止分享，請重試。', 'Could not stop sharing. Try again.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(Uri url) async {
    try {
      await Clipboard.setData(ClipboardData(text: url.toString()));
      if (mounted) _message(t('已複製觀看連結。', 'Viewing link copied.'));
    } on Object {
      if (mounted) _message(t('請選取上方網址複製。', 'Select and copy the link above.'));
    }
  }

  String _format(int timestamp, {bool date = true}) {
    final time = taipeiTime(timestamp);
    final clock =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return date ? '${time.month}/${time.day} $clock' : clock;
  }

  @override
  Widget build(BuildContext context) {
    final house = _house;
    final share = _share;
    final synced =
        share != null &&
        house != null &&
        jsonEncode(share.household.toJson()) == jsonEncode(house.toJson());
    final observation = house == null
        ? null
        : synced && _shareKnown
        ? share.observation
        : observeHousehold(house, _now);
    final theme = widget.settings.activeTheme;
    final media = MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(widget.settings.fontScale),
      disableAnimations: widget.settings.disableAnimations,
      accessibleNavigation: widget.settings.accessibleNavigation,
    );
    return Theme(
      data: theme,
      child: MediaQuery(
        data: media,
        child: Scaffold(
          appBar: AppBar(title: Text(householdTitle(widget.settings.locale))),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                  children: [
                    if (_loading || _busy) const LinearProgressIndicator(),
                    if (!_loading && widget.sharing is HouseholdPlayerService)
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _editProfile,
                        icon: const Icon(Icons.account_circle_outlined),
                        label: Text(t('我的住戶資料', 'My resident profile')),
                      ),
                    if (_storeFailed)
                      TextButton(
                        onPressed: _load,
                        child: Text(
                          t('存檔讀取失敗，重試', 'Could not read the save. Retry'),
                        ),
                      ),
                    if (!_loading && !_storeFailed && house == null) ...[
                      _FloorPlan(english: _en),
                      const SizedBox(height: 20),
                      Text(
                        householdDescription(widget.settings.locale),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _busy ? null : _edit,
                        icon: const Icon(Icons.home_outlined),
                        label: Text(t('建立家庭', 'Set up a home')),
                      ),
                    ],
                    if (house != null && observation != null) ...[
                      Text(house.name, style: theme.textTheme.headlineMedium),
                      const SizedBox(height: 4),
                      Text(
                        t(
                          '台灣時間 · ${_format(_now)}',
                          'Taiwan time · ${_format(_now)}',
                        ),
                      ),
                      const SizedBox(height: 16),
                      _FloorPlan(
                        english: _en,
                        residents: house.residents,
                        layout: house.layout,
                        activity: observation.current,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _busy || _storeFailed ? null : _edit,
                            icon: const Icon(Icons.edit_outlined),
                            label: Text(t('編輯家庭', 'Edit household')),
                          ),
                          if (widget.sharing != null && !synced)
                            FilledButton.icon(
                              onPressed: _busy ? null : _publish,
                              icon: const Icon(Icons.ios_share),
                              label: Text(
                                share == null
                                    ? t('分享家庭', 'Share household')
                                    : t('重試同步', 'Retry sync'),
                              ),
                            ),
                        ],
                      ),
                      if (widget.sharing == null)
                        Text(
                          t(
                            '登入主 App 帳號即可分享家庭。',
                            'Sign in to the main app to share.',
                          ),
                        ),
                      if (share != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          t('家庭觀看網址', 'Viewing link'),
                          style: theme.textTheme.titleMedium,
                        ),
                        SelectableText(share.path.toString()),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => _copy(share.path),
                              child: Text(t('複製網址', 'Copy link')),
                            ),
                            TextButton(
                              onPressed: _busy || _storeFailed ? null : _revoke,
                              child: Text(t('停止分享', 'Stop sharing')),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        t('住戶', 'Residents'),
                        style: theme.textTheme.titleLarge,
                      ),
                      for (final event in observation.current)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: _Portrait(
                            house.residents[event.index],
                            event.index,
                          ),
                          title: Text(event.name),
                          trailing:
                              house.partnerId != null &&
                                  house.partnerId ==
                                      house.residents[event.index].id
                              ? Text(t("情侶", "Partner"))
                              : null,
                          subtitle: Text(_activity(event.activity, _en)),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        t('近期日常', 'Recent activity'),
                        style: theme.textTheme.titleLarge,
                      ),
                      if (observation.events.isEmpty)
                        Text(
                          t(
                            '下一項活動開始後，這裡會出現紀錄。',
                            'The next activity will appear here when it starts.',
                          ),
                        ),
                      for (final event in observation.events.take(14))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Text(
                            '${_format(event.at)} · ${event.name} · ${_activity(event.activity, _en)}',
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _activities = {
  'arrive': ('搬進小屋', 'Moved in'),
  'sleep': ('睡覺', 'Sleeping'),
  'breakfast': ('吃早餐', 'Having breakfast'),
  'lunch': ('吃午餐', 'Having lunch'),
  'dinner': ('吃晚餐', 'Having dinner'),
  'read': ('看書', 'Reading'),
  'cook': ('煮飯', 'Cooking'),
  'watch': ('看電視', 'Watching TV'),
  'chat': ('聊天', 'Chatting'),
  'water': ('照顧植物', 'Tending plants'),
  'rest': ('休息', 'Resting'),
};

String _activity(String id, bool english) {
  if (id.startsWith('custom:')) {
    return (jsonDecode(id.substring(7)) as List)
        .skip(1)
        .where((v) => v != '')
        .join(' ');
  }
  if (id.startsWith('pref:')) return id.substring(5);
  final label = _activities[id] ?? _activities['rest']!;
  return english ? label.$2 : label.$1;
}

const _portraitColors = [
  Color(0xff9c563c),
  Color(0xff386b5c),
  Color(0xff815980),
  Color(0xff6d5d40),
];

class _Portrait extends StatelessWidget {
  const _Portrait(this.resident, this.index, {this.radius = 16});

  final Resident resident;
  final int index;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final photo = resident.photo;
    return CircleAvatar(
      radius: radius,
      backgroundColor: _portraitColors[index],
      foregroundColor: Colors.white,
      foregroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
      child: Text(resident.name.characters.first),
    );
  }
}

class _FloorPlan extends StatelessWidget {
  const _FloorPlan({
    required this.english,
    this.layout = "laneway",
    this.residents = const [],
    this.activity = const [],
  });

  final bool english;
  final String layout;
  final List<Resident> residents;
  final List<HouseholdEvent> activity;

  static const _stations = {
    'sleep': [
      Offset(72, 107),
      Offset(181, 107),
      Offset(72, 153),
      Offset(181, 153),
    ],
    'read': [
      Offset(364, 143),
      Offset(285, 130),
      Offset(325, 163),
      Offset(405, 154),
    ],
    'water': [
      Offset(54, 522),
      Offset(104, 525),
      Offset(156, 520),
      Offset(201, 505),
    ],
    'cook': [
      Offset(637, 323),
      Offset(548, 322),
      Offset(582, 388),
      Offset(635, 382),
    ],
    'dine': [
      Offset(486, 450),
      Offset(547, 450),
      Offset(486, 534),
      Offset(547, 534),
    ],
    'lounge': [
      Offset(110, 325),
      Offset(166, 325),
      Offset(220, 325),
      Offset(99, 370),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final used = <String, int>{};
    Offset mapPoint(String room, Offset p) {
      final m = layoutTransforms[layout]?[room];
      return m == null ? p : Offset(p.dx * m[0] + m[2], p.dy * m[1] + m[3]);
    }

    const labelRooms = {
      '臥室': 'sleep',
      '書房': 'read',
      '衛浴': 'bath',
      '客廳': 'lounge',
      '廚房': 'cook',
      '餐廳': 'dine',
      '花園': 'water',
      '玄關': 'entry',
    };
    final markers = <Widget>[];
    for (final event in activity) {
      final station = stationOf(event.activity);
      final slot = used[station] ?? 0;
      used[station] = slot + 1;
      final pos = mapPoint(station, _stations[station]![slot]);
      markers.add(
        Positioned(
          left: pos.dx - 24,
          top: pos.dy - 24,
          width: 48,
          height: 48,
          child: IconButton(
            tooltip: event.name,
            padding: EdgeInsets.zero,
            onPressed: () => _inspect(context, event),
            icon: DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: _Portrait(
                  residents[event.index],
                  event.index,
                  radius: 18,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 720 / 600,
      child: FittedBox(
        child: SizedBox(
          width: 720,
          height: 600,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/${layout}_house.png',
                  package: 'taiwan_brawl_game_household',
                  semanticLabel: english ? 'Furnished floor plan' : '小屋家具配置平面圖',
                ),
              ),
              for (final (x, y, zh, en) in const [
                (30.0, 28.0, '臥室', 'Bedroom'),
                (270.0, 184.0, '書房', 'Study'),
                (583.0, 135.0, '衛浴', 'Bath'),
                (28.0, 266.0, '客廳', 'Living'),
                (518.0, 378.0, '廚房', 'Kitchen'),
                (400.0, 411.0, '餐廳', 'Dining'),
                (29.0, 496.0, '花園', 'Garden'),
                (252.0, 496.0, '玄關', 'Entry'),
              ])
                Positioned(
                  left: mapPoint(labelRooms[zh]!, Offset(x, y)).dx,
                  top: mapPoint(labelRooms[zh]!, Offset(x, y)).dy,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xfffcf8ec),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      child: Text(
                        english ? en : zh,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontSize: 19,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff36463b),
                        ),
                      ),
                    ),
                  ),
                ),
              ...markers,
            ],
          ),
        ),
      ),
    );
  }

  void _inspect(BuildContext context, HouseholdEvent event) {
    String clock(int ms) {
      final time = taipeiTime(ms);
      return '${time.hour.toString().padLeft(2, "0")}:${time.minute.toString().padLeft(2, "0")}';
    }

    final range = event.until == null
        ? clock(event.at)
        : '${clock(event.at)} – ${clock(event.until!)}';
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(event.name),
        content: Text('${_activity(event.activity, english)} · $range'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(english ? 'Close' : '關閉'),
          ),
        ],
      ),
    );
  }
}

class _ResidentDraft {
  _ResidentDraft(Resident? resident)
    : name = TextEditingController(text: resident?.name),
      id =
          resident?.id ??
          List.generate(
            16,
            (_) => math.Random.secure()
                .nextInt(256)
                .toRadixString(16)
                .padLeft(2, '0'),
          ).join(),
      job = TextEditingController(text: resident?.job),
      age = TextEditingController(text: '${resident?.age ?? 25}'),
      gender = resident?.gender ?? '未指定',
      traits = {...?resident?.traits},
      likes = {
        ...?resident?.likes,
        for (final id in resident?.interests ?? <String>[])
          if (_coreWords.containsKey(id)) _coreWords[id]!,
      },
      dislikes = {...?resident?.dislikes},
      events = [...?resident?.events],
      interests = {...?resident?.interests},
      favorite = resident?.favorite,
      wake = resident?.wake ?? 7,
      bed = resident?.bed ?? 23,
      social = resident?.social ?? 'neutral',
      photo = resident?.photo;

  final TextEditingController name;
  final String id;
  final TextEditingController job, age;
  String gender;
  final Set<String> interests, traits, likes, dislikes;
  final List<ResidentEvent> events;
  String? photo, favorite;
  int wake, bed;
  String social;
  void dispose() {
    name.dispose();
    job.dispose();
    age.dispose();
  }
}

class _HouseholdEditor extends StatefulWidget {
  const _HouseholdEditor({
    this.loadAccountPhoto,
    this.members = const [],
    this.hasPartner = false,
    this.profileOnly = false,
    required this.roster,
    required this.initial,
    required this.now,
    required this.english,
  });
  final List<Resident> roster;
  final List<HouseholdMember> members;
  final Future<Uint8List> Function()? loadAccountPhoto;
  final bool hasPartner, profileOnly;
  final Household? initial;
  final int now;
  final bool english;

  @override
  State<_HouseholdEditor> createState() => _HouseholdEditorState();
}

class _HouseholdEditorState extends State<_HouseholdEditor> {
  late bool choosing = !widget.profileOnly;
  late String? partnerId = widget.initial?.partnerId;
  String? get selfId =>
      widget.members.where((m) => m.self).firstOrNull?.profile.id;
  late String layout = widget.initial?.layout ?? "laneway";
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _residents = [
    if (widget.initial case final house?)
      for (final resident in house.residents)
        _ResidentDraft(
          widget.members
                  .where((m) => m.profile.id == resident.id)
                  .firstOrNull
                  ?.profile ??
              resident,
        )
    else
      _ResidentDraft(null),
  ];
  final _form = GlobalKey<FormState>();
  bool _picking = false;
  String? _photoError;
  String t(String zh, String en) => widget.english ? en : zh;

  @override
  void dispose() {
    _name.dispose();
    for (final resident in _residents) {
      resident.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto(
    _ResidentDraft resident, {
    bool fromAccount = false,
  }) async {
    setState(() {
      _picking = true;
      _photoError = null;
    });
    try {
      final Uint8List? bytes;
      if (fromAccount) {
        bytes = await widget.loadAccountPhoto!();
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          withData: true,
        );
        if (result == null) return;
        bytes = result.files.single.bytes;
      }
      if (!mounted) return;
      if (bytes == null || bytes.length > 8 * 1024 * 1024) {
        throw const FormatException();
      }
      final photo = await _smallPng(bytes);
      if (mounted) setState(() => resident.photo = photo);
    } on Object {
      if (mounted) {
        setState(
          () => _photoError = fromAccount
              ? t(
                  '無法讀取帳號頭貼，可以重試或自行上傳。',
                  'Could not load your account photo. Try again or upload a photo.',
                )
              : t(
                  '請選擇可開啟、且小於 8 MB 的照片。',
                  'Choose a supported photo under 8 MB.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<String> _smallPng(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (descriptor.width * descriptor.height > 40_000_000) {
          throw const FormatException();
        }
        final codec = await descriptor.instantiateCodec(
          targetWidth: descriptor.width >= descriptor.height ? 144 : null,
          targetHeight: descriptor.width >= descriptor.height ? null : 144,
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final png = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (png == null) throw const FormatException();
            return base64Encode(
              png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
            );
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  String? _validate(String? value, int max) =>
      value == null || value.trim().isEmpty || value.trim().length > max
      ? t('請輸入名稱（最多 $max 字元）', 'Enter a name (up to $max characters)')
      : null;

  void _save() {
    if (!_form.currentState!.validate()) return;
    final initial = widget.initial;
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = initial == null ? null : observeHousehold(initial, now);
    if (_residents.any((r) => r.wake == r.bed)) {
      setState(
        () => _photoError = t(
          '起床和睡覺時間需不同。',
          'Choose different wake and bed times.',
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      Household(
        partnerId:
            _residents.any((r) => r.id == selfId) &&
                _residents.any((r) => r.id == partnerId)
            ? partnerId
            : null,
        layout: layout,
        archive: [
          for (final r in [
            ...widget.roster,
            ...?initial?.residents,
          ].where((r) => r.id?.startsWith("member-") != true))
            if (r.id != null && !_residents.any((draft) => draft.id == r.id)) r,
        ],
        since: initial == null ? null : now,
        carried: previous?.current ?? const [],
        history: previous?.events.reversed.toList() ?? const [],
        name: _name.text.trim(),
        createdAt: widget.initial?.createdAt ?? widget.now,
        residents: [
          for (final resident in _residents)
            Resident(
              resident.name.text.trim(),
              interests: interestIds
                  .where(resident.interests.contains)
                  .toList(),
              id: resident.id,
              job: resident.job.text.trim(),
              age: int.parse(resident.age.text),
              gender: resident.gender,
              traits: resident.traits.toList(),
              likes: resident.likes.toList(),
              dislikes: resident.dislikes.toList(),
              events: List.of(resident.events),
              favorite: resident.favorite,
              wake: resident.wake,
              bed: resident.bed,
              social: resident.social,
              photo: resident.photo,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (choosing) {
      return AlertDialog(
        title: Text(t('先選戶型', 'Choose a floor plan')),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              children: [
                for (final item in layoutNames.entries)
                  ListTile(
                    selected: item.key == layout,
                    leading: Icon(
                      item.key == layout
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    onTap: () => setState(() => layout = item.key),
                    title: Text(_layoutLabel(item.key, widget.english)),
                    subtitle: Image.asset(
                      'assets/${item.key}_house.png',
                      package: 'taiwan_brawl_game_household',
                      height: 96,
                      alignment: Alignment.centerLeft,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('取消', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => setState(() => choosing = false),
            child: Text(t('下一步：加入住戶', 'Next: add residents')),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text(
        widget.profileOnly
            ? t('我的住戶資料', 'My resident profile')
            : widget.initial == null
            ? t('建立家庭', 'Set up a home')
            : t('編輯家庭', 'Edit household'),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.profileOnly)
                  Text(
                    t(
                      '儲存後，好友可直接選這份資料入住，也能在分享小屋時顯示你的角色。',
                      'Friends can add this profile to their household and show it on their shared page.',
                    ),
                  ),
                if (!widget.profileOnly)
                  TextFormField(
                    controller: _name,
                    decoration: InputDecoration(
                      labelText: t('家庭名稱', 'Household name'),
                    ),
                    maxLength: 40,
                    validator: (value) => _validate(value, 40),
                  ),
                if ([
                  ...widget.roster,
                  ...widget.members.map((m) => m.profile),
                ].any((r) => !_residents.any((d) => d.id == r.id)))
                  Wrap(
                    children: [
                      for (final r in [
                        ...widget.roster,
                        ...widget.members.map((m) => m.profile),
                      ].where((r) => !_residents.any((d) => d.id == r.id)))
                        ActionChip(
                          label: Text(
                            widget.profileOnly
                                ? t(
                                    '套用 ${r.name} 的資料',
                                    'Use ${r.name}’s details',
                                  )
                                : r.id == selfId
                                ? t('加入我（${r.name}）', 'Add me (${r.name})')
                                : r.id?.startsWith('member-') == true
                                ? t('加入好友 ${r.name}', 'Add friend ${r.name}')
                                : t('加入 ${r.name}', 'Add ${r.name}'),
                          ),
                          onPressed: _residents.length >= 4
                              ? null
                              : () => setState(() {
                                  if (widget.profileOnly ||
                                      (_residents.length == 1 &&
                                          _residents.first.name.text.isEmpty)) {
                                    final blank = _residents.removeLast();
                                    WidgetsBinding.instance
                                        .addPostFrameCallback(
                                          (_) => blank.dispose(),
                                        );
                                  }
                                  _residents.add(_ResidentDraft(r));
                                }),
                        ),
                    ],
                  ),
                for (final (index, resident) in _residents.indexed)
                  Padding(
                    key: ObjectKey(resident),
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _Portrait(
                              Resident(
                                resident.name.text.trim().isEmpty
                                    ? '?'
                                    : resident.name.text.trim(),
                                photo: resident.photo,
                              ),
                              index,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                t('住戶 ${index + 1}', 'Resident ${index + 1}'),
                              ),
                            ),
                            if (_residents.length > 1)
                              IconButton(
                                tooltip: t('移除住戶', 'Remove resident'),
                                onPressed: _picking
                                    ? null
                                    : () {
                                        setState(() {
                                          _residents.remove(resident);
                                          if (resident.id == partnerId ||
                                              resident.id == selfId) {
                                            partnerId = null;
                                          }
                                        });
                                        WidgetsBinding.instance
                                            .addPostFrameCallback(
                                              (_) => resident.dispose(),
                                            );
                                      },
                                icon: const Icon(Icons.person_remove_outlined),
                              ),
                          ],
                        ),
                        if (!widget.profileOnly &&
                            resident.id != selfId &&
                            _residents.any((r) => r.id == selfId))
                          CheckboxListTile(
                            title: Text(t('和我是情侶', 'My partner')),
                            subtitle:
                                partnerId != null && partnerId != resident.id
                                ? Text(
                                    t(
                                      '小屋裡已有情侶',
                                      'You already have a household partner',
                                    ),
                                  )
                                : null,
                            value: partnerId == resident.id,
                            onChanged:
                                partnerId == resident.id ||
                                    (partnerId == null &&
                                        (resident.id.startsWith('member-')
                                            ? widget.members.any(
                                                (m) =>
                                                    m.profile.id ==
                                                        resident.id &&
                                                    m.canPair,
                                              )
                                            : !widget.hasPartner))
                                ? (v) => setState(
                                    () => partnerId = v == true
                                        ? resident.id
                                        : null,
                                  )
                                : null,
                          ),
                        if (resident.id.startsWith('member-') &&
                            !widget.profileOnly)
                          ListTile(
                            title: Text(resident.name.text),
                            subtitle: Text(
                              resident.id == selfId
                                  ? t('我的住戶資料', 'My resident profile')
                                  : t('好友的住戶資料', 'Friend’s resident profile'),
                            ),
                          )
                        else ...[
                          TextFormField(
                            controller: resident.name,
                            decoration: InputDecoration(
                              labelText: t('住戶名字', 'Resident name'),
                            ),
                            maxLength: 24,
                            validator: (value) => _validate(value, 24),
                          ),
                          Wrap(
                            children: [
                              Tooltip(
                                message: widget.loadAccountPhoto == null
                                    ? t(
                                        '登入並設定帳號頭貼後即可使用',
                                        'Sign in and set an account photo to use it',
                                      )
                                    : t(
                                        '套用目前的帳號頭貼',
                                        'Use your current account photo',
                                      ),
                                child: TextButton.icon(
                                  onPressed:
                                      _picking ||
                                          widget.loadAccountPhoto == null
                                      ? null
                                      : () => _pickPhoto(
                                          resident,
                                          fromAccount: true,
                                        ),
                                  icon: const Icon(
                                    Icons.account_circle_outlined,
                                  ),
                                  label: Text(t('使用帳號頭貼', 'Use account photo')),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _picking
                                    ? null
                                    : () => _pickPhoto(resident),
                                icon: const Icon(Icons.photo_outlined),
                                label: Text(t('自行上傳', 'Upload photo')),
                              ),
                              if (resident.photo != null)
                                TextButton(
                                  onPressed: _picking
                                      ? null
                                      : () => setState(
                                          () => resident.photo = null,
                                        ),
                                  child: Text(t('移除照片', 'Remove photo')),
                                ),
                            ],
                          ),
                          _ResidentDetails(
                            resident: resident,
                            english: widget.english,
                            changed: () => setState(() {}),
                          ),
                          DropdownButtonFormField<String>(
                            decoration: InputDecoration(
                              labelText: t('最喜歡', 'Favorite'),
                            ),
                            key: ValueKey(resident.favorite),
                            initialValue: resident.favorite ?? '',
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(t('無指定', 'None')),
                              ),
                              for (final id in resident.interests)
                                DropdownMenuItem(
                                  value: id,
                                  child: Text(_activity(id, widget.english)),
                                ),
                            ],
                            onChanged: (v) => setState(
                              () => resident.favorite = v == '' ? null : v,
                            ),
                          ),
                          for (final wake in [true, false])
                            DropdownButtonFormField<int>(
                              decoration: InputDecoration(
                                labelText: wake
                                    ? t('起床', 'Wake time')
                                    : t('睡覺', 'Bedtime'),
                              ),
                              initialValue: wake ? resident.wake : resident.bed,
                              items: [
                                for (var h = 0; h < 24; h++)
                                  DropdownMenuItem(
                                    value: h,
                                    child: Text(
                                      '${h.toString().padLeft(2, "0")}:00',
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() {
                                if (wake) {
                                  resident.wake = v!;
                                } else {
                                  resident.bed = v!;
                                }
                              }),
                            ),
                          DropdownButtonFormField<String>(
                            decoration: InputDecoration(
                              labelText: t('相處習慣', 'Social habit'),
                            ),
                            initialValue: resident.social,
                            items: [
                              for (final item in [
                                ('quiet', t('喜歡獨處', 'Quiet')),
                                ('neutral', t('隨性', 'Easygoing')),
                                ('social', t('喜歡找人', 'Outgoing')),
                              ])
                                DropdownMenuItem(
                                  value: item.$1,
                                  child: Text(item.$2),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => resident.social = v!),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (_photoError case final error?)
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (!widget.profileOnly && _residents.length < 4)
                  OutlinedButton.icon(
                    onPressed: _picking
                        ? null
                        : () => setState(
                            () => _residents.add(_ResidentDraft(null)),
                          ),
                    icon: const Icon(Icons.person_add_alt),
                    label: Text(t('新增住戶', 'Add resident')),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (!widget.profileOnly)
          TextButton(
            onPressed: () => setState(() => choosing = true),
            child: Text(t('戶型', 'Floor plan')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('取消', 'Cancel')),
        ),
        FilledButton(
          onPressed: _picking ? null : _save,
          child: Text(
            widget.profileOnly
                ? t('儲存我的資料', 'Save profile')
                : t('儲存家庭', 'Save household'),
          ),
        ),
      ],
    );
  }
}
