import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';

import 'voxels.dart';

enum VoxelFinish {
  timber,
  stone,
  rust,
  sand,
  fabric,
  foliage,
  water,
  iron,
  brass,
  glass,
  cloud,
}

/// Stable spatial noise. Adjacent cells share a patch when sampled on a
/// larger grid, while a second sample adds small grains within that patch.
int _noise(int x, int y, int z, int seed) {
  var hash = (x * 73856093 ^ y * 19349663 ^ z * 83492791 ^ seed) & 0xffffffff;
  hash = ((hash ^ (hash >> 16)) * 0x45d9f3b) & 0xffffffff;
  return (hash ^ (hash >> 16)) % 100;
}

int _tint(int rgb, int r, int g, int b) {
  int channel(int shift, int delta) =>
      ((rgb >> shift & 255) + delta).clamp(0, 255);
  return channel(16, r) << 16 | channel(8, g) << 8 | channel(0, b);
}

int sandBaseColor(double wetness) {
  final dark = (wetness * 28).round();
  return _tint(0xe6bf85, -dark, -dark, -(dark * .65).round());
}

/// Coherent color patches on stepped terrain, with a slight cell-by-cell
/// variation. The irregular phases keep the surface free of a checkerboard.
int terrainShade(VoxelFinish finish, int rgb, int x, int y, int z) {
  final phase =
      (x + (x / 3).floor() + y + (y / 5).floor() + z + (z / 7).floor()) % 3;
  final patch = _noise(x >> 2, y >> 2, z >> 2, 41);
  final fine = _noise(x, y, z, 63);
  final relief = switch (finish) {
    VoxelFinish.stone => patch < 22 ? -12 : (fine < 12 ? 12 : 0),
    VoxelFinish.foliage => patch < 34 ? -12 : (fine < 15 ? 12 : 0),
    VoxelFinish.timber => fine < 22 ? -12 : 0,
    VoxelFinish.sand =>
      fine < 4
          ? 11
          : fine > 96
          ? -10
          : patch < 27
          ? -4
          : 0,
    _ => fine < 18 ? -6 : 0,
  };
  final shade = relief + (phase - 1) * 2;
  return _tint(rgb, shade, shade, shade);
}

const quayPropCellSize = 1 / 32;
const _motifCellSize = 1 / 16;

/// Surface colors for the trial pier props. Large features set the tone,
/// then a few nearby shades keep shared edges distinct.
int _faceShade(
  VoxelFinish finish,
  int rgb,
  int seed,
  int grainAxis,
  int axis,
  int sign,
  int u,
  int v,
  int? left,
  int? below,
  double cellSize,
) {
  final faceSeed = seed ^ (17 * axis + sign);
  final (uAxis, vAxis) = switch (axis) {
    0 => (1, 2),
    1 => (2, 0),
    _ => (0, 1),
  };
  final fine = _noise(u, v, 0, faceSeed);
  // Finer surface cells add detail without shrinking seams and wood grain.
  final motifScale = math.min(1, cellSize / _motifCellSize);
  final motifU = (u * motifScale).floor();
  final motifV = (v * motifScale).floor();
  final shade = switch (finish) {
    VoxelFinish.timber when axis == grainAxis =>
      (math.max(motifU, motifV) +
                      math.min(motifU, motifV) ~/ 3 +
                      (motifU ~/ 6 + motifV ~/ 5) % 2) %
                  5 ==
              1
          ? -14
          : 3,
    VoxelFinish.timber => _woodGrain(
      uAxis == grainAxis ? motifU : motifV,
      vAxis == grainAxis ? motifU : motifV,
      faceSeed,
    ),
    VoxelFinish.fabric =>
      motifV == 0 || motifU == 0
          ? -14
          : _noise(motifU ~/ 5, motifV ~/ 4, 0, faceSeed) < 37
          ? 9
          : 0,
    VoxelFinish.sand =>
      fine < 3
          ? -16
          : fine > 96
          ? 16
          : _noise(u ~/ 7, (v + u ~/ 3) ~/ 4, 0, faceSeed) < 35
          ? -5
          : 1,
    VoxelFinish.stone =>
      (motifV +
                      motifU ~/ 3 +
                      _noise(motifU ~/ 4, motifV ~/ 6, 0, faceSeed) ~/ 38) %
                  13 ==
              1
          ? 19
          : _noise(motifU ~/ 5, motifV ~/ 3, 1, faceSeed) < 32
          ? -12
          : fine < 10
          ? 10
          : 0,
    VoxelFinish.rust =>
      _noise(motifU ~/ 3, motifV ~/ 2, 0, faceSeed) < (motifV < 2 ? 60 : 30)
          ? -22
          : fine < 16
          ? 14
          : 0,
    VoxelFinish.water =>
      _noise(u ~/ 2, (v + u ~/ 5) ~/ 7, 0, faceSeed) < 18
          ? 9
          : _noise(u ~/ 6, v ~/ 12, 0, faceSeed) < 23
          ? -7
          : 0,
    VoxelFinish.iron => motifU == 0 || motifV == 0 ? 9 : (fine < 12 ? -9 : 0),
    VoxelFinish.brass => motifU == 0 || motifV == 0 ? 9 : (fine < 14 ? -8 : 0),
    VoxelFinish.glass =>
      motifU <= 1 || (motifU + motifV * 2) % 11 == 0 ? 16 : -5,
    VoxelFinish.cloud => _noise(u ~/ 3, v ~/ 2, 0, faceSeed) < 27 ? -8 : 0,
    VoxelFinish.foliage =>
      _noise(motifU ~/ 3, motifV ~/ 3, 0, faceSeed) < 35 ? -10 : 4,
  };
  const variations = [-5, -2, 0, 2, 5];
  for (var step = 0; step < variations.length; step++) {
    final delta = shade + variations[(fine + step) % variations.length];
    final color = switch (finish) {
      VoxelFinish.timber => _tint(rgb, delta, delta * 4 ~/ 5, delta * 2 ~/ 3),
      VoxelFinish.sand => _tint(rgb, delta, delta, delta * 3 ~/ 4),
      VoxelFinish.rust => _tint(rgb, delta * 2 ~/ 3, delta, delta),
      VoxelFinish.water => _tint(rgb, delta ~/ 2, delta, delta),
      _ => _tint(rgb, delta, delta, delta),
    };
    if (color != left && color != below) return color;
  }
  return rgb;
}

int _woodGrain(int along, int across, int seed) {
  final bend = _noise(along ~/ 9, across ~/ 5, 0, seed) ~/ 44;
  final streak = _noise((along + across * 3) ~/ 7, across + bend, 1, seed);
  return switch (streak) {
    < 13 => -21,
    < 34 => -11,
    > 85 => 13,
    _ => 0,
  };
}

/// Small colored cells on box surfaces, retaining the original dimensions
/// for interaction rays. Interior volume is represented by columns.
MeshGeometry coloredBlock(
  VoxelFinish finish,
  int rgb,
  int seed,
  double w,
  double h,
  double d, {
  double cellSize = quayPropCellSize,
}) {
  assert(cellSize >= quayPropCellSize);

  int count(double length) => math.max(1, (length / cellSize).ceil());
  final nx = count(w);
  final ny = count(h);
  final nz = count(d);
  final grainAxis = h >= w && h >= d
      ? 1
      : d > w
      ? 2
      : 0;
  final voxels = Voxels(cellSize);
  for (var x = 0; x < nx; x++) {
    for (var z = 0; z < nz; z++) {
      voxels.column(x, z, ny, (_) => rgb);
    }
  }
  return voxels.build(
    faceColor: (axis, sign, u, v, left, below) =>
        (finish == VoxelFinish.sand || finish == VoxelFinish.water) &&
            (axis != 1 || sign < 0)
        ? rgb
        : _faceShade(
            finish,
            rgb,
            seed,
            grainAxis,
            axis,
            sign,
            u,
            v,
            left,
            below,
            cellSize,
          ),
    extent: (w, h, d),
    offset: (-w / 2, -h / 2, -d / 2),
  );
}
