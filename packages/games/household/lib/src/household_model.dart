import 'dart:convert';

class ResidentEvent {
  const ResidentEvent({
    required this.name,
    required this.icon,
    required this.places,
    this.phase = 0,
    required this.days,
    required this.minutes,
    required this.slot,
    required this.note,
  });
  final String name, icon, note;
  final List<String> places;
  final int days, minutes, slot, phase;
  factory ResidentEvent.fromJson(Map<String, dynamic> j) => ResidentEvent(
    name: j['name'],
    icon: j['icon'],
    note: j['note'],
    places: List<String>.from(j['places']),
    days: j['days'],
    phase: j['phase'] ?? 0,
    minutes: j['minutes'],
    slot: j['slot'],
  );
  Map<String, Object?> toJson() => {
    'name': name,
    'icon': icon,
    'note': note,
    'places': places,
    'days': days,
    'phase': phase,
    'minutes': minutes,
    'slot': slot,
  };
}

String stationOf(String activity) {
  if (activity.startsWith('custom:')) {
    return (jsonDecode(activity.substring(7)) as List).first as String;
  }
  return switch (activity) {
    'sleep' => 'sleep',
    'read' || 'pref:看書' || 'pref:寫程式' => 'read',
    'water' || 'pref:園藝' || 'pref:曬太陽' => 'water',
    'cook' || 'pref:下廚' => 'cook',
    'dinner' || 'breakfast' || 'lunch' || 'pref:咖啡' || 'pref:喝茶' => 'dine',
    _ => 'lounge',
  };
}

typedef HouseholdMember = ({
  Resident profile,
  bool self,
  bool canPair,
  int revision,
});
typedef HouseholdPlayerData = ({
  Household? home,
  List<Resident> roster,
  int revision,
  List<HouseholdMember> members,
  bool hasPartner,
});

abstract interface class HouseholdPlayerService {
  Future<void> saveProfile(Resident profile, int revision);
  Future<HouseholdPlayerData> loadPlayer();
  Future<int> savePlayer(Household house, int revision);
}

const interestIds = ['read', 'cook', 'watch', 'chat', 'water'];
const taipeiOffset = Duration(hours: 8);
const _minute = Duration.millisecondsPerMinute;
const _day = Duration.millisecondsPerDay;

class Resident {
  const Resident(
    this.name, {
    this.interests = const [],
    this.photo,
    this.id,
    this.age = 25,
    this.job = '',
    this.gender = '未指定',
    this.traits = const [],
    this.likes = const [],
    this.dislikes = const [],
    this.events = const [],
    this.favorite,
    this.wake = 7,
    this.bed = 23,
    this.social = "neutral",
  });
  factory Resident.fromJson(Map<String, dynamic> json) => Resident(
    json['name'] as String,
    id: json['id'],
    age: json['age'] ?? 25,
    job: json['job'] ?? '',
    gender: json['gender'] ?? '未指定',
    traits: List<String>.from(json['traits'] ?? []),
    likes: List<String>.from(json['likes'] ?? []),
    dislikes: List<String>.from(json['dislikes'] ?? []),
    events: [for (final e in json['events'] ?? []) ResidentEvent.fromJson(e)],
    interests: List<String>.from(json['interests'] as List),
    photo: json['photo'] as String?,
    favorite: json['favorite'] as String?,
    wake: json['wake'] as int? ?? 7,
    bed: json['bed'] as int? ?? 23,
    social: json['social'] as String? ?? 'neutral',
  );

  final String name;
  final List<String> interests;
  final String? photo, favorite, id;
  final String job, gender;
  final int age;
  final List<String> traits, likes, dislikes;
  final List<ResidentEvent> events;
  final int wake, bed;
  final String social;

  Map<String, Object?> toJson() => {
    'name': name,
    'interests': interests,
    'photo': photo,
    'id': id,
    'age': age,
    'gender': gender,
    'job': job,
    'traits': traits,
    'likes': likes,
    'dislikes': dislikes,
    'events': events.map((e) => e.toJson()).toList(),
    'favorite': favorite,
    'wake': wake,
    'bed': bed,
    'social': social,
  };
}

class Household {
  const Household({
    required this.name,
    required this.residents,
    required this.createdAt,
    this.since,
    this.partnerId,
    this.layout = "laneway",
    this.archive = const [],
    this.history = const [],
    this.carried = const [],
  });
  factory Household.fromJson(Map<String, dynamic> json, {int? createdAt}) =>
      Household(
        archive: [for (final r in json['archive'] ?? []) Resident.fromJson(r)],
        partnerId: json['partnerId'],
        layout: json['layout'] ?? 'laneway',
        since: json['since'] as int?,
        history: _events(json['history']),
        carried: _events(json['carried']),
        name: json['name'] as String,
        residents: [
          for (final row in json['residents'] as List)
            Resident.fromJson(row as Map<String, dynamic>),
        ],
        createdAt: createdAt ?? json['createdAt'] as int,
      );

  final String name;
  final List<Resident> residents;
  final List<Resident> archive;
  final String layout;
  final String? partnerId;
  final int createdAt;
  final int? since;
  final List<HouseholdEvent> history, carried;
  static List<HouseholdEvent> _events(dynamic rows) => [
    for (final r in (rows as List? ?? []))
      HouseholdEvent.fromJson(r as Map<String, dynamic>),
  ];

  Map<String, Object?> toJson() => {
    'name': name,
    'layout': layout,
    if (partnerId != null) 'partnerId': partnerId,
    'residents': [for (final resident in residents) resident.toJson()],
  };
}

class HouseholdEvent {
  const HouseholdEvent(
    this.at,
    this.index,
    this.name,
    this.activity, [
    this.until,
  ]);
  factory HouseholdEvent.fromJson(Map<String, dynamic> json) => HouseholdEvent(
    json['at'] as int,
    json['index'] as int,
    json['name'] as String,
    json['activity'] as String,
    json['until'] as int?,
  );

  final int at;
  final int index;
  final String name;
  final String activity;
  final int? until;
  Map<String, Object?> toJson() => {
    'at': at,
    'index': index,
    'name': name,
    'activity': activity,
    'until': until,
  };
}

class HouseholdObservation {
  const HouseholdObservation(this.current, this.events);
  factory HouseholdObservation.fromJson(Map<String, dynamic> json) {
    List<HouseholdEvent> read(String key) => [
      for (final row in json[key] as List)
        HouseholdEvent.fromJson(row as Map<String, dynamic>),
    ];
    return HouseholdObservation(read('current'), read('events'));
  }

  final List<HouseholdEvent> current;
  final List<HouseholdEvent> events;
}

class HouseholdShare {
  const HouseholdShare({
    required this.path,
    required this.revision,
    required this.household,
    required this.observation,
  });

  final Uri path;
  final int revision;
  final Household household;
  final HouseholdObservation observation;
}

abstract interface class HouseholdStore {
  Future<Household?> load();
  Future<void> save(Household house);
}

abstract interface class HouseholdShareService {
  Future<HouseholdShare?> load();
  Future<HouseholdShare> publish(Household house, HouseholdShare? previous);
  Future<void> revoke(HouseholdShare share);
}

DateTime taipeiTime(int milliseconds) => DateTime.fromMillisecondsSinceEpoch(
  milliseconds,
  isUtc: true,
).add(taipeiOffset);

HouseholdObservation observeHousehold(Household house, int now) {
  const duration = 30 * _minute;
  final slot = now ~/ duration * duration;
  final since = house.since ?? house.createdAt;
  final events = house.history
      .where((e) => e.at < since && e.at >= now - 2 * _day)
      .toList();
  if (house.since == null && since >= now - 2 * _day) {
    for (final (i, r) in house.residents.indexed) {
      events.add(HouseholdEvent(since, i, r.name, 'arrive'));
    }
  }
  var current = <HouseholdEvent>[];
  for (var at = slot - 2 * _day; at <= slot; at += duration) {
    if (at + duration <= since) continue;
    final tick = (at + taipeiOffset.inMilliseconds) ~/ duration;
    final half = tick % 48;
    final actions = <String>[];
    final customTimes = <int, (int, int)>{};
    final free = <int>[];
    int? initiator;
    for (final (i, r) in house.residents.indexed) {
      final elapsed = (half - 2 * r.wake) % 48;
      final choice = tick + i;
      const words = {'read': '看書', 'cook': '下廚', 'water': '園藝', 'watch': '追劇'};
      final options = [
        ...r.interests.where(
          (id) => id != 'chat' && !r.dislikes.contains(words[id]),
        ),
        ...r.likes.where((x) => x != '聊天').map((x) => 'pref:$x'),
      ];
      var action = options.isEmpty ? 'rest' : options[choice % options.length];
      if (r.favorite != null &&
          r.favorite != 'chat' &&
          !r.dislikes.contains(words[r.favorite]) &&
          choice % 3 != 0) {
        action = r.favorite!;
      }
      if (elapsed >= (2 * (r.bed - r.wake)) % 48) {
        action = 'sleep';
      } else if (elapsed == 0) {
        action = 'breakfast';
      } else if (half == 24) {
        action = 'lunch';
      } else if (half == 36) {
        action = 'dinner';
      } else {
        free.add(i);
      }
      if (r.dislikes.contains('聊天')) free.remove(i);
      if (elapsed < (2 * (r.bed - r.wake)) % 48) {
        for (final e in r.events) {
          final delta = (half - e.slot) % 48;
          final day = (tick - delta) ~/ 48;
          if (day % e.days != e.phase ||
              delta >= e.minutes ~/ 30 ||
              delta > elapsed) {
            continue;
          }
          final start = at - delta * duration;
          final length = (e.minutes ~/ 30).clamp(
            1,
            (2 * (r.bed - r.wake)) % 48 - elapsed + delta,
          );
          customTimes[i] = (start, start + length * duration);
          action =
              'custom:${jsonEncode([e.places[day % e.places.length], e.icon, e.name, e.note])}';
          free.remove(i);
          break;
        }
      }
      if (free.contains(i)) {
        final interval = r.social == 'quiet'
            ? 16
            : r.social == 'social' || r.favorite == 'chat'
            ? 3
            : r.interests.contains('chat')
            ? 4
            : 8;
        if ((choice + 2) % interval == 0) initiator ??= i;
      }
      actions.add(action);
    }
    if (initiator != null && free.contains(initiator) && free.length > 1) {
      actions[initiator] = 'chat';
      actions[free.firstWhere((i) => i != initiator)] = 'chat';
    }
    current = [];
    for (final (i, r) in house.residents.indexed) {
      final sleep = actions[i] == 'sleep';
      final start = sleep ? at - ((half - r.bed * 2) % 48) * duration : at;
      final until = sleep
          ? at + ((r.wake * 2 - half) % 48) * duration
          : at + duration;
      final old = house.carried
          .where(
            (e) =>
                e.index == i &&
                e.name == r.name &&
                (e.until ?? 0) > at &&
                (e.until ?? 0) > since,
          )
          .firstOrNull;
      final pairIntact =
          house.carried
              .where(
                (e) =>
                    e.activity == 'chat' &&
                    e.index < house.residents.length &&
                    house.residents[e.index].name == e.name,
              )
              .length ==
          2;
      current.add(
        old != null && (old.activity != 'chat' || pairIntact)
            ? old
            : HouseholdEvent(
                customTimes[i]?.$1 ?? start,
                i,
                r.name,
                actions[i],
                customTimes[i]?.$2 ?? until,
              ),
      );
    }
    final chatting = current.where((p) => p.activity == 'chat').toList();
    if (chatting.length == 1) {
      final p = chatting.single;
      current[p.index] = HouseholdEvent(
        at,
        p.index,
        p.name,
        'rest',
        at + duration,
      );
    }
    if (at < since || (house.since == null && at == since)) continue;
    final groups = <String>{};
    for (final e in current) {
      if (e.at != at) continue;
      if (['chat', 'breakfast', 'lunch', 'dinner'].contains(e.activity)) {
        if (!groups.add(e.activity)) continue;
        events.add(
          HouseholdEvent(
            at,
            e.index,
            current
                .where((p) => p.activity == e.activity)
                .map((p) => p.name)
                .join('、'),
            e.activity,
            e.until,
          ),
        );
      } else {
        events.add(e);
      }
    }
  }
  return HouseholdObservation(current, events.reversed.take(48).toList());
}

int roomFor(String activity) => switch (activity) {
  'sleep' => 0,
  'read' || 'water' => 1,
  'breakfast' || 'lunch' || 'dinner' || 'cook' => 3,
  _ => 2,
};
