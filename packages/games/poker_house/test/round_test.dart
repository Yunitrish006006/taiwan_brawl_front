import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:taiwan_brawl_game_poker_house/round.dart';

void main() {
  test('500 tables conserve cards and resolve all human decisions', () {
    final endings = <String>{};
    final combinations = <String>{};
    for (var seed = 0; seed < 500; seed++) {
      final r = IslandRound(Random(seed));
      expect(r.crews.toSet(), hasLength(4));
      expect(r.crews.map((g) => g.size).toSet(), {3, 4, 5});
      combinations.add((r.crews.map((g) => g.index).toList()..sort()).join());
      final stock = [...r.deck, ...r.hands.expand((h) => h)];
      final counts = <IslandCard, int>{};
      for (final c in stock) {
        counts.update(c, (n) => n + 1, ifAbsent: () => 1);
      }
      expect(counts.values, everyElement(3));
      expect(stock.length, r.crews.fold<int>(0, (n, g) => n + 9 * g.size));
      for (var step = 0; r.phase != TablePhase.finished; step++) {
        expect(step, lessThan(stock.length * 2));
        if (r.offer != null && seed.isEven) {
          endings.add(r.phase.name);
          r.accept();
          expect(r.winner, 0);
        } else if (r.phase == TablePhase.claim) {
          r.pass();
        } else {
          expect(r.hands.first, hasLength(8));
          r.discard(0);
        }
      }
      expect(
        r.deck.length + r.hands.expand((h) => h).length + r.discards.length,
        stock.length,
      );
    }
    expect(endings, {'claim', 'discard'});
    expect(combinations.length, greaterThan(1));
  });
  test('highest completed meld must use incoming member and suit', () {
    IslandCard c(int n, int suit) => (crew: Crew.harbor, member: n, suit: suit);
    expect(bestMeld([c(1, 1), c(2, 1), c(3, 1), c(3, 1)], c(3, 1))?.points, 8);
    expect(bestMeld([c(1, 0), c(1, 0), c(2, 1), c(3, 2)], c(1, 0))?.points, 6);
    expect(bestMeld([c(1, 0), c(1, 0), c(1, 0)], c(2, 1)), isNull);
  });
}
