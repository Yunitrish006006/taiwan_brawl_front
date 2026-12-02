import 'dart:math';

enum Crew {
  harbor(3, '港口', 'Harbor'),
  lantern(3, '燈會', 'Lanterns'),
  market(4, '夜市', 'Night Market'),
  forest(4, '山林', 'Forest'),
  reef(5, '珊瑚', 'Reef'),
  rail(5, '環島', 'Railway');

  const Crew(this.size, this.zh, this.en);
  final int size;
  final String zh, en;
}

typedef IslandCard = ({Crew crew, int member, int suit});
typedef Meld = ({bool group, bool flush, int points});

Meld? bestMeld(List<IslandCard> held, IslandCard incoming) {
  final others = held.where((c) => c.crew == incoming.crew);
  final matches = others.where((c) => c.member == incoming.member);
  Meld? best;
  if (matches.length >= 2) {
    final flush = matches.where((c) => c.suit == incoming.suit).length >= 2;
    best = (group: false, flush: flush, points: flush ? 6 : 3);
  }
  bool complete(Iterable<IslandCard> cards) =>
      {incoming.member, ...cards.map((c) => c.member)}.length ==
      incoming.crew.size;
  if (complete(others)) {
    final flush = complete(others.where((c) => c.suit == incoming.suit));
    final points = (incoming.crew.size - 2) * 4 * (flush ? 2 : 1);
    if (points > (best?.points ?? 0)) {
      best = (group: true, flush: flush, points: points);
    }
  }
  return best;
}

enum TablePhase { discard, claim, finished }

class IslandRound {
  IslandRound(Random random) {
    final pool = Crew.values.toList()..shuffle(random);
    crews = [
      for (final size in [3, 4, 5]) pool.firstWhere((g) => g.size == size),
    ];
    crews.add(pool.firstWhere((g) => !crews.contains(g)));
    crews.shuffle(random);
    for (final crew in crews) {
      for (var member = 1; member <= crew.size; member++) {
        for (var suit = 0; suit < 3; suit++) {
          deck.addAll(List.filled(3, (crew: crew, member: member, suit: suit)));
        }
      }
    }
    deck.shuffle(random);
    for (final hand in hands) {
      for (var i = 0; i < 7; i++) {
        hand.add(deck.removeLast());
      }
    }
    _draw();
  }
  late final List<Crew> crews;
  final deck = <IslandCard>[];
  final hands = List.generate(4, (_) => <IslandCard>[]);
  final discards = <({int seat, IslandCard card})>[];
  int turn = 0;
  int? winner;
  TablePhase phase = TablePhase.discard;
  Meld? offer;
  int _nextClaim = 1;
  late IslandCard incoming;

  void accept() {
    if (phase == TablePhase.finished || offer == null) return;
    winner = 0;
    phase = TablePhase.finished;
  }

  void pass() {
    if (phase != TablePhase.claim) return;
    _checkClaims();
    _playBots();
  }

  void discard(int index) {
    if (turn != 0 || phase != TablePhase.discard) return;
    _drop(index);
    _playBots();
  }

  void _playBots() {
    while (turn != 0 && phase == TablePhase.discard) {
      if (offer != null) {
        winner = turn;
        phase = TablePhase.finished;
        return;
      }
      final hand = hands[turn];
      int value(IslandCard c) {
        final crew = hand.where((other) => other.crew == c.crew);
        final members = crew.map((c) => c.member).toSet().length;
        final copies = crew.where((other) => other.member == c.member).length;
        return max(
          copies * 3,
          8 - 2 * (c.crew.size - members) - (copies > 1 ? 3 : 0),
        );
      }

      var index = 0;
      for (var i = 1; i < hand.length; i++) {
        if (value(hand[i]) < value(hand[index])) index = i;
      }
      _drop(index);
    }
  }

  void _draw() {
    offer = null;
    if (deck.isEmpty) {
      phase = TablePhase.finished;
      return;
    }
    incoming = deck.removeLast();
    offer = bestMeld(hands[turn], incoming);
    hands[turn].add(incoming);
    phase = TablePhase.discard;
  }

  void _drop(int index) {
    incoming = hands[turn].removeAt(index);
    discards.add((seat: turn, card: incoming));
    _nextClaim = 1;
    _checkClaims();
  }

  void _checkClaims() {
    while (_nextClaim < 4) {
      final seat = (turn + _nextClaim++) % 4;
      offer = bestMeld(hands[seat], incoming);
      if (offer == null) continue;
      if (seat == 0) {
        phase = TablePhase.claim;
      } else {
        winner = seat;
        phase = TablePhase.finished;
      }
      return;
    }
    turn = (turn + 1) % 4;
    _draw();
  }
}
