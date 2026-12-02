part of 'household_screen.dart';

const _coreWords = {
  'read': '看書',
  'cook': '下廚',
  'watch': '追劇',
  'chat': '聊天',
  'water': '園藝',
};

String _layoutLabel(String key, bool english) => english
    ? const {
        'laneway': 'Lane house',
        'courtyard': 'Courtyard home',
        'loft': 'Gallery apartment',
        'terrace': 'Terrace house',
      }[key]!
    : layoutNames[key]!;

class _ResidentDetails extends StatelessWidget {
  const _ResidentDetails({
    required this.resident,
    required this.english,
    required this.changed,
  });
  final _ResidentDraft resident;
  final bool english;
  final VoidCallback changed;
  String t(String zh, String en) => english ? en : zh;

  String? conflict(String trait) {
    for (final pair in conflictPairs) {
      if (pair.contains(trait)) {
        final other = pair.firstWhere((v) => v != trait);
        if (resident.traits.contains(other)) return other;
      }
    }
    return null;
  }

  void cycle(BuildContext context, String word) {
    final r = resident;
    if (r.likes.contains(word)) {
      if (r.dislikes.length >= 10) {
        _notice(context, t('不喜歡已達 10 項', 'Dislikes are full'));
        return;
      }
      r.likes.remove(word);
      r.dislikes.add(word);
    } else if (r.dislikes.remove(word)) {
      // The third tap clears this preference.
    } else {
      if (r.likes.length >= 10) {
        _notice(context, t('喜歡已達 10 項', 'Likes are full'));
        return;
      }
      r.likes.add(word);
    }
    for (final e in _coreWords.entries.where((e) => e.value == word)) {
      if (r.likes.contains(word)) {
        r.interests.add(e.key);
      } else {
        r.interests.remove(e.key);
        if (r.favorite == e.key) r.favorite = null;
      }
    }
    changed();
  }

  void _notice(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> editEvent(BuildContext context, [int? index]) async {
    final event = await showDialog<ResidentEvent>(
      context: context,
      builder: (_) => _EventEditor(
        initial: index == null ? null : resident.events[index],
        english: english,
      ),
    );
    if (event == null || !context.mounted) return;
    if (index == null) {
      resident.events.add(event);
    } else {
      resident.events[index] = event;
    }
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final r = resident;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: r.job,
          maxLength: 40,
          decoration: InputDecoration(labelText: t('職業', 'Occupation')),
        ),
        TextFormField(
          controller: r.age,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: t('歲數', 'Age')),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            return n == null || n < 0 || n > 120
                ? t('請輸入 0～120 歲', 'Enter an age from 0 to 120')
                : null;
          },
        ),
        DropdownButtonFormField<String>(
          initialValue: r.gender,
          decoration: InputDecoration(labelText: t('性別', 'Gender')),
          items: [
            for (final g in ['未指定', '男', '女'])
              DropdownMenuItem(value: g, child: Text(g)),
          ],
          onChanged: (v) {
            r.gender = v!;
            changed();
          },
        ),
        ExpansionTile(
          title: Text(
            t(
              '性格（${r.traits.length}/10）',
              'Personality (${r.traits.length}/10)',
            ),
          ),
          children: [
            for (final group in traitGroups.entries)
              _group(context, group.key, [
                for (final v in group.value)
                  FilterChip(
                    label: Text(
                      conflict(v) == null ? v : '$v × ${conflict(v)}',
                    ),
                    selected: r.traits.contains(v),
                    onSelected: conflict(v) != null
                        ? null
                        : (on) {
                            if (on && r.traits.length >= 10) {
                              _notice(
                                context,
                                t('最多 10 個性格', 'Choose up to 10 traits'),
                              );
                              return;
                            }
                            if (on) {
                              r.traits.add(v);
                            } else {
                              r.traits.remove(v);
                            }
                            changed();
                          },
                  ),
              ]),
          ],
        ),
        ExpansionTile(
          title: Text(t('喜歡和不喜歡', 'Likes and dislikes')),
          subtitle: Text('♥ ${r.likes.length}/10   ⊘ ${r.dislikes.length}/10'),
          children: [
            Text(
              t(
                '點一下喜歡，再點不喜歡，第三下清除。',
                'Tap to like, tap again to dislike, then clear.',
              ),
            ),
            for (final group in preferenceGroups.entries)
              _group(context, group.key, [
                for (final word in group.value)
                  ActionChip(
                    avatar: r.likes.contains(word)
                        ? const Icon(Icons.favorite, size: 16)
                        : r.dislikes.contains(word)
                        ? const Icon(Icons.block, size: 16)
                        : null,
                    label: Text(word),
                    onPressed: () => cycle(context, word),
                  ),
              ]),
          ],
        ),
        for (final (index, e) in r.events.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${e.icon} ${e.name}'),
            subtitle: Text(
              '${_slotLabel(e.slot)} · ${e.minutes} min · ${e.places.map((p) => eventPlaces[p]).join("、")}',
            ),
            onTap: () => editEvent(context, index),
            trailing: IconButton(
              tooltip: t('移除事件', 'Remove event'),
              icon: const Icon(Icons.close),
              onPressed: () {
                r.events.removeAt(index);
                changed();
              },
            ),
          ),
        if (r.events.length < 8)
          TextButton.icon(
            onPressed: () => editEvent(context),
            icon: const Icon(Icons.add_alarm),
            label: Text(t('新增自訂事件', 'Add custom event')),
          ),
      ],
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> chips) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            Wrap(spacing: 5, runSpacing: 2, children: chips),
          ],
        ),
      );
}

String _slotLabel(int slot) =>
    '${(slot ~/ 2).toString().padLeft(2, "0")}:${slot.isEven ? "00" : "30"}';

class _EventEditor extends StatefulWidget {
  const _EventEditor({this.initial, required this.english});
  final ResidentEvent? initial;
  final bool english;
  @override
  State<_EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<_EventEditor> {
  late final name = TextEditingController(text: widget.initial?.name);
  late final note = TextEditingController(text: widget.initial?.note);
  late final places = {...?widget.initial?.places};
  late int phase = widget.initial?.phase ?? 0;
  int get today =>
      (DateTime.now().millisecondsSinceEpoch + taipeiOffset.inMilliseconds) ~/
      Duration.millisecondsPerDay;
  late var days = widget.initial?.days ?? 1,
      minutes = widget.initial?.minutes ?? 30,
      slot = widget.initial?.slot ?? 20;
  late var icon = widget.initial?.icon ?? eventIcons.first;
  String? error;
  String t(String zh, String en) => widget.english ? en : zh;
  @override
  void dispose() {
    name.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('自訂事件', 'Custom event')),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: name,
              maxLength: 32,
              decoration: InputDecoration(labelText: t('名稱', 'Name')),
            ),
            Wrap(
              spacing: 4,
              children: [
                for (final v in eventIcons)
                  ChoiceChip(
                    selected: v == icon,
                    label: Text(v),
                    onSelected: (_) => setState(() => icon = v),
                  ),
              ],
            ),
            _select(
              t('頻率', 'Frequency'),
              days,
              {
                1: t('每天', 'Daily'),
                2: t('每兩天', 'Every two days'),
                7: t('每週', 'Weekly'),
              },
              (v) {
                days = v;
                phase = today % v;
              },
            ),
            if (days == 7)
              _select(t('星期', 'Weekday'), phase, {
                for (var i = 0; i < 7; i++)
                  i: const ['週四', '週五', '週六', '週日', '週一', '週二', '週三'][i],
              }, (v) => phase = v),
            _select(t('開始時間（台灣時間）', 'Start (Taiwan time)'), slot, {
              for (var i = 0; i < 48; i++) i: _slotLabel(i),
            }, (v) => slot = v),
            _select(t('做多久', 'Duration'), minutes, {
              for (final i in [30, 60, 90, 120]) i: '$i min',
            }, (v) => minutes = v),
            Text(t('地點（可多選）', 'Locations (select one or more)')),
            Wrap(
              spacing: 4,
              children: [
                for (final p in eventPlaces.entries)
                  FilterChip(
                    selected: places.contains(p.key),
                    label: Text(p.value),
                    onSelected: (on) => setState(() {
                      if (on) {
                        places.add(p.key);
                      } else {
                        places.remove(p.key);
                      }
                    }),
                  ),
              ],
            ),
            TextField(
              controller: note,
              maxLength: 80,
              decoration: InputDecoration(labelText: t('事件小字', 'Caption')),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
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
        onPressed: () {
          if (name.text.trim().isEmpty || places.isEmpty) {
            setState(
              () => error = t('請填名稱，並選至少一個地點。', 'Enter a name and a location.'),
            );
            return;
          }
          Navigator.pop(
            context,
            ResidentEvent(
              name: name.text.trim(),
              icon: icon,
              places: places.toList(),
              days: days,
              phase: phase,
              minutes: minutes,
              slot: slot,
              note: note.text.trim(),
            ),
          );
        },
        child: Text(t('儲存事件', 'Save event')),
      ),
    ],
  );
  Widget _select(
    String label,
    int value,
    Map<int, String> options,
    void Function(int) update,
  ) => DropdownButtonFormField<int>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final o in options.entries)
        DropdownMenuItem(value: o.key, child: Text(o.value)),
    ],
    onChanged: (v) => setState(() => update(v!)),
  );
}
