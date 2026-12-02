import 'dart:math' as math;

import 'voxel_materials.dart';
import 'voxels.dart';

enum RockProfile { slab, spire, broken, outcrop }

/// Each tier is a footprint at a different height, measured as a fraction
/// of the rock's envelope. Clipped corners use the same block grid as ledges.
typedef _Tier = (
  double x,
  double z,
  double w,
  double d,
  double top,
  double cut,
);

const _tiers = <RockProfile, List<_Tier>>{
  RockProfile.slab: [
    (0, 0, 1, 1, .52, .19),
    (-.10, -.05, .79, .72, .84, .18),
    (.02, -.12, .50, .47, 1, .12),
  ],
  RockProfile.spire: [
    (0, .02, 1, .96, .36, .25),
    (.06, -.12, .70, .74, .74, .24),
    (.18, -.17, .43, .48, 1, .16),
  ],
  RockProfile.broken: [
    (0, 0, 1, 1, .27, .21),
    (-.23, .09, .52, .79, .77, .17),
    (-.26, .12, .40, .64, 1, .15),
    (.24, -.12, .50, .74, .56, .23),
    (.27, -.24, .37, .48, .73, .16),
  ],
  RockProfile.outcrop: [
    (0, 0, 1, 1, .33, .19),
    (.09, -.17, .81, .66, .61, .18),
    (.16, -.23, .66, .53, .85, .16),
    (.26, -.31, .44, .37, 1, .13),
    (-.23, .16, .48, .61, .51, .16),
  ],
};

class QuayRocks {
  // Shape steps are 12.5 cm wide. Surface color cells are 6.25 cm wide.
  static const _colorCell = 1 / 16;
  static const _shapeStep = _colorCell * 2;
  final _blocks = Voxels(_colorCell);

  void add(
    RockProfile profile,
    double x,
    double z,
    double width,
    double depth,
    double height, {
    required int variant,
    bool mirrored = false,
  }) {
    final cx = (x / _shapeStep).round(), cz = (z / _shapeStep).round();
    final w = math.max(2, (width / _shapeStep).floor());
    final d = math.max(2, (depth / _shapeStep).floor());
    final h = math.max(1, (height / _shapeStep).round());
    final tones = [0x69757b, 0x768181, 0x7d7e76, 0x626f79];
    for (var dz = 0; dz < d; dz++) {
      for (var dx = 0; dx < w; dx++) {
        final u = ((dx + .5) / w - .5) * (mirrored ? -1 : 1);
        final v = (dz + .5) / d - .5;
        var top = 0.0;
        for (final (tx, tz, tw, td, level, cut) in _tiers[profile]!) {
          final ox = (u - tx).abs() / tw;
          final oz = (v - tz).abs() / td;
          if (ox <= .5 && oz <= .5 && ox + oz <= 1 - cut) {
            top = math.max(top, level);
          }
        }
        if (top == 0) continue;
        final baseX = 2 * (cx + dx - w ~/ 2);
        final baseZ = 2 * (cz + dz - d ~/ 2);
        final columnHeight = math.max<int>(1, (h * top).round()) << 1;
        for (var sz = 0; sz < 2; sz++) {
          for (var sx = 0; sx < 2; sx++) {
            final gx = baseX + sx, gz = baseZ + sz;
            _blocks.column(gx, gz, columnHeight, (gy) {
              final seam = gy + (gx >> 2) - (gz >> 3) + variant;
              final rgb = gy < 2 + (variant + dx + dz) % 3
                  ? 0x4a5b5c
                  : seam % 19 == 0 && (gx + gz + variant) % 11 < 8
                  ? 0x91958b
                  : tones[(variant + (seam >> 4)) % tones.length];
              return terrainShade(VoxelFinish.stone, rgb, gx, gy, gz);
            });
          }
        }
      }
    }
  }

  Voxels get blocks => _blocks;
}
