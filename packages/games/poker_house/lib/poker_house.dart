import 'dart:math';
import 'package:flutter/material.dart';
import 'package:user_ui_settings/user_ui_settings.dart';
import 'round.dart';

bool _english(String locale) => locale.toLowerCase().startsWith('en');
String pokerTitle(String locale) =>
    _english(locale) ? 'Island Poker House' : '島嶼撲克屋';
String pokerDescription(String locale) => _english(locale)
    ? 'Draw and discard to collect a crew or a triple.'
    : '摸一張、打一張，搶先湊齊團體或三條。';

class PokerHouse extends StatefulWidget {
  const PokerHouse({super.key, required this.settings});
  final GameUiSettings settings;
  @override
  State<PokerHouse> createState() => _PokerHouseState();
}

class _PokerHouseState extends State<PokerHouse> {
  final random = Random();
  late IslandRound round = IslandRound(random);
  @override
  Widget build(BuildContext context) {
    final locale = widget.settings.locale;
    final en = _english(locale);
    String t(String zh, String english) => en ? english : zh;
    String crew(Crew c) => en ? c.en : c.zh;
    String seat(int index) =>
        index == 0 ? t('你', 'You') : t('電腦 $index', 'CPU $index');
    String card(IslandCard c) =>
        '${crew(c.crew)} ${c.member} ${['●', '◆', '▲'][c.suit]}';
    final status = round.phase;
    final offer = round.offer;
    final meld = offer == null
        ? ''
        : '${offer.flush ? t('同花', 'Flush ') : ''}${offer.group ? t('成團', 'Crew') : t('三條', 'Triple')} · ${offer.points} ${t('分', 'pts')}';
    final history = round.discards.reversed.take(4);
    return Scaffold(
      appBar: AppBar(title: Text(pokerTitle(locale))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t('本局四組', 'Crews in play'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final g in round.crews)
                  Chip(label: Text('${crew(g)}  1–${g.size}')),
              ],
            ),
            Text(
              t(
                '同一團集齊所有號碼就能成團；同團同號三張是三條。同花分數加倍。',
                'Collect every number from one crew, or three copies of one member. A matching suit doubles the score.',
              ),
            ),
            const Divider(),
            Text(
              t(
                '牌堆剩 ${round.deck.length} 張',
                'Draw pile · ${round.deck.length}',
              ),
            ),
            for (final play in history)
              Text('${seat(play.seat)} → ${card(play.card)}'),
            const SizedBox(height: 16),
            Text(switch (status) {
              TablePhase.finished =>
                round.winner == null
                    ? t('流局', 'Draw game')
                    : '${seat(round.winner!)} · $meld',
              TablePhase.claim => t('可以接牌', 'Claim this discard'),
              TablePhase.discard => t('選一張手牌打出', 'Choose a card to discard'),
            }, style: Theme.of(context).textTheme.titleLarge),
            Text('${t('本次牌張', 'Current card')} · ${card(round.incoming)}'),
            if (status != TablePhase.finished && offer != null)
              FilledButton(
                onPressed: () => setState(round.accept),
                child: Text(
                  '${status == TablePhase.claim ? t('接牌', 'Claim') : t('自摸', 'Win on draw')} · $meld',
                ),
              ),
            if (status == TablePhase.claim)
              OutlinedButton(
                onPressed: () => setState(round.pass),
                child: Text(t('過', 'Pass')),
              ),
            const SizedBox(height: 12),
            Text(t('你的手牌', 'Your hand')),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < round.hands.first.length; i++)
                  OutlinedButton(
                    onPressed: status == TablePhase.discard
                        ? () => setState(() => round.discard(i))
                        : null,
                    child: Text(card(round.hands.first[i])),
                  ),
              ],
            ),
            if (status == TablePhase.finished)
              FilledButton(
                onPressed: () => setState(() => round = IslandRound(random)),
                child: Text(t('再開一桌', 'Play again')),
              ),
          ],
        ),
      ),
    );
  }
}
