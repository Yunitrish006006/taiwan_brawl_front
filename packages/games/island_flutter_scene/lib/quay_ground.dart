import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';

import 'voxel_materials.dart';
import 'voxels.dart';

const _cell = 1 / 16;
const _step = 1 / 32;
const _bottom = -.25;
const _left = -160, _right = 160, _near = -213, _far = 155;
// Overlapping shoulders form long, broken ridges across the wind direction.
const _dunes = [
  (-4.55, -3.85, 2.30, 1.24, .19),
  (-3.2, -3.02, 2.45, 1.31, .14),
  (-5.0, -2.47, 1.14, 1.1, .065),
  (4.2, -3.2, 2.8, 1.7, .20),
  (5.45, -3.7, 1.65, 1.15, .13),
  (-3.05, 2.9, 2.4, 1.8, .24),
  (-2.62, 2.1, 1.7, 1.3, .105),
  (.1, 3.9, 2.5, 2.6, -.075),
  (3.4, 5.28, 2.7, 1.5, .21),
  (4.95, 5.06, 1.3, 1.02, .12),
  (7.0, 2.6, 1.4, 2.2, .18),
];

double _surface(double x, double z) {
  var height = 0.0;
  final crestWander = .22 * math.sin(1.52 * x) + .11 * math.sin(2.9 * x + z);
  for (final (cx, cz, width, depth, rise) in _dunes) {
    final dx = (x - cx) / width;
    final dz = (z - cz - crestWander * dx) / depth;
    final ridge = dx + .34 * dz;
    final slipFace = dz + .25 * dx * dx;
    final footprint = math.max(
      0.0,
      1 - ridge * ridge - slipFace * slipFace * (slipFace > 0 ? 1 : 1.45),
    );
    height += rise * footprint * footprint;
  }
  // The smallest wind ripples break up the rim without forming steps at the
  // mouth of the cave or under props that stand on the flat ground.
  final crest = height.clamp(0.0, .12);
  return height + crest * .16 * math.sin(9 * z + 2.4 * math.sin(1.8 * x));
}

class QuayGround {
  final _drifts = <(double, double, double, double, double, bool)>[];

  /// An uneven ridge at the foot of a static object and a smaller shoulder
  /// on its eastern flank. The main ridge drifts toward the spawn viewpoint.
  void accumulate(double x, double z, double w, double d, double rise) {
    accumulateEdge(x - w * .14, z - d * .49, w * .56 + .22, .34 + rise, rise);
    accumulateEdge(
      x + w * .47,
      z + d * .13,
      d * .45 + .15,
      .27 + rise,
      rise * .63,
      alongZ: true,
    );
  }

  /// Place a sand ridge along a visible face. Span and falloff are half-widths.
  void accumulateEdge(
    double x,
    double z,
    double span,
    double falloff,
    double rise, {
    bool alongZ = false,
  }) {
    _drifts.add((x, z, span, falloff, rise, alongZ));
  }

  double _height(double x, double z) {
    final original = _surface(x, z);
    var deposit = 0.0;
    for (final (cx, cz, span, falloffWidth, rise, alongZ) in _drifts) {
      final offsetX = x - cx, offsetZ = z - cz;
      final dx = (alongZ ? offsetZ : offsetX) / span;
      final dz = (alongZ ? offsetX : offsetZ) / falloffWidth;
      if (dx.abs() >= 1.15 || dz.abs() >= 1.15) continue;
      final edge = dz + .26 * dx + .19 * dx * dx;
      final falloff = math.max(0.0, 1 - dx * dx - edge * edge);
      deposit = math.max(deposit, rise * falloff * falloff);
    }
    final routeClearance = math.max(
      ((x.abs() - 1.18) / .52).clamp(0.0, 1.0),
      ((z + 4.3) / .65).clamp(0.0, 1.0),
    );
    return original + deposit * routeClearance;
  }

  double heightAt(double x, double z) {
    final gx = (x / _cell).floor(), gz = (z / _cell).floor();
    return (_height((gx + .5) * _cell, (gz + .5) * _cell) / _step).round() *
        _step;
  }

  MeshGeometry buildSand() {
    final sand = Voxels(_cell);
    for (var z = _near; z < _far; z++) {
      for (var x = _left; x < _right; x++) {
        final wx = (x + .5) * _cell, wz = (z + .5) * _cell;
        final height = ((heightAt(wx, wz) - _bottom) / _step).round();
        final shoreline = math.min(
          math.min(x - _left, _right - x),
          math.min(z - _near, _far - z),
        );
        final wet = ((18 - shoreline) / 18).clamp(0.0, 1.0);
        final base = sandBaseColor(wet);
        sand.column(
          x,
          z,
          height,
          (y) =>
              y == 0 ? 0xba9468 : terrainShade(VoxelFinish.sand, base, x, 0, z),
        );
      }
    }
    // Light the whole slope continuously across its block steps. A wider
    // sample keeps individual wind ripples from turning into dark outlines.
    final normals = <(int, int), (double, double, double)>{};
    return sand.build(
      offset: (0, _bottom, 0),
      verticalStep: _step,
      groundNormal: (x, z) => normals.putIfAbsent((x, z), () {
        final wx = x * _cell, wz = z * _cell;
        const reach = .18;
        final dx =
            (_height(wx + reach, wz) - _height(wx - reach, wz)) / (2 * reach);
        final dz =
            (_height(wx, wz + reach) - _height(wx, wz - reach)) / (2 * reach);
        final length = math.sqrt(dx * dx + dz * dz + 1);
        return (-dx / length, 1 / length, -dz / length);
      }),
    );
  }
}

void addGrass(
  Voxels blocks,
  double x,
  double z, {
  required QuayGround ground,
  required bool dense,
  required int seed,
}) {
  final rng = math.Random(seed);
  const olive = [0x62773c, 0x778b46, 0x9ba05a];
  const coastal = [0x375936, 0x4d733e, 0x718844, 0x879950];
  final colors = dense ? coastal : olive;
  for (var blade = 0; blade < (dense ? 47 : 11); blade++) {
    final angle = rng.nextDouble() * math.pi * 2;
    final spread = math.sqrt(rng.nextDouble());
    final radius = (dense ? .43 : .21) * spread;
    final bx = x + math.cos(angle) * radius;
    final bz = z + math.sin(angle) * radius * .75;
    final gx = (bx / blocks.size).round(), gz = (bz / blocks.size).round();
    final root = (ground.heightAt(bx, bz) / blocks.size).round();
    final height = dense ? 13 + rng.nextInt(19) : 7 + rng.nextInt(11);
    final base = colors[rng.nextInt(colors.length - 1)];
    final stem = dense ? 3 : 2;
    final direction = math.cos(angle) >= 0 ? 1 : -1;
    for (var y = 0; y < height; y++) {
      final bend = y < height * .54 ? 0 : (y - height * .54) ~/ 6 + 1;
      final width = y >= height - 3 ? 1 : stem;
      for (var dx = 0; dx < width; dx++) {
        blocks.set(
          gx + dx + bend * direction,
          root + y,
          gz,
          y > height * .80 ? colors.last : base,
        );
      }
    }
  }
}
