import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:island_flutter_scene/quay_bounds.dart';
import 'package:island_flutter_scene/quay_ground.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'loaded cart fits through the cave mouth down to the delivery point',
    () {
      final ground = QuayGround()
        ..accumulateEdge(-2.18, -6.08, .74, .68, .25)
        ..accumulateEdge(2.18, -6.08, .74, .68, .25)
        ..accumulateEdge(-1.62, -6.22, .38, .43, .18)
        ..accumulateEdge(1.62, -6.22, .38, .43, .18);
      expect(ground.heightAt(1.62, -6.22), greaterThan(.12));
      bool clear(double x, double z, double r) =>
          quayPassable(x, z, r, const <Rect>[]);
      for (double z = -4.5; z >= -10; z -= .1) {
        expect(clear(0, z, .9), isTrue, reason: 'cart at z=$z');
        expect(clear(0, z + 1.5, .25), isTrue);
        for (final x in [-.55, .55]) {
          expect(ground.heightAt(x, z), 0, reason: 'wheel at ($x, $z)');
        }
      }
      expect(clear(1.2, -7, .9), isFalse);
      expect(clear(0, -11.5, .9), isFalse);
      expect(clear(4, -8, .25), isFalse);
    },
  );
  test('sand has playable steps and a dry hollow', () {
    final ground = QuayGround();
    expect(ground.heightAt(-3.05, 2.9), greaterThanOrEqualTo(.25));
    expect(ground.heightAt(.1, 3.9), closeTo(-.0625, .001));
    for (var x = -8.0; x < 8; x += .0625) {
      final step = ground.heightAt(x + .0625, 2.9) - ground.heightAt(x, 2.9);
      expect(step.abs(), lessThanOrEqualTo(.0625));
    }
  });
  test('sand collects along a crate and tapers away', () {
    final ground = QuayGround()..accumulate(0, 0, 1.44, 1.12, .215);
    expect(ground.heightAt(-.2, -.56), greaterThan(.15));
    expect(ground.heightAt(-.2, -.84), lessThan(ground.heightAt(-.2, -.56)));
    expect(ground.heightAt(-.2, -1.25), 0);
    expect(ground.heightAt(-.2, .66), 0);
  });
  test('boundary rock deposits extend along the inward face', () {
    final ground = QuayGround()
      ..accumulateEdge(8.72, 0, 1.2, .58, .25, alongZ: true);
    expect(ground.heightAt(8.5, .55), greaterThan(.07));
    expect(ground.heightAt(8.1, 0), 0);
  });
}
