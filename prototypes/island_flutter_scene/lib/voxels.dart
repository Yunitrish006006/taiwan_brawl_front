import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';

final _linearRgb = List<double>.generate(256, (index) {
  final channel = index / 255;
  return channel <= .04045
      ? channel / 12.92
      : math.pow((channel + .055) / 1.055, 2.4).toDouble();
});

double voxelColor(int rgb, int shift) => _linearRgb[rgb >> shift & 255];

/// Cubic cells and solid terrain columns, stored without interior geometry.
class Voxels {
  Voxels(this.size);
  final double size;
  final _cells = <(int, int, int), int>{};
  final _columns = <(int, int), (int, int Function(int))>{};

  void set(int x, int y, int z, int rgb) => _cells[(x, y, z)] = rgb;

  void column(int x, int z, int height, int Function(int) shade) {
    if (height > (_columns[(x, z)]?.$1 ?? 0)) {
      _columns[(x, z)] = (height, shade);
    }
  }

  MeshGeometry build({
    int Function(int x, int y, int z, int color)? surfaceColor,
    int Function(int axis, int sign, int u, int v, int? left, int? below)?
    faceColor,
    (double, double, double)? extent,
    double? verticalStep,
    (double, double, double) Function(int x, int z)? groundNormal,
    (double, double, double) offset = (0, 0, 0),
  }) {
    final (ex, ey, ez) =
        extent ?? (double.infinity, double.infinity, double.infinity);
    final (ox, oy, oz) = offset;
    final dy = verticalStep ?? size;
    // The positive U and V axes are shared across each family of parallel faces.
    const axes = [(0, -1), (0, 1), (1, -1), (1, 1), (2, -1), (2, 1)];
    final planes = <(int, int), Map<(int, int), int>>{};
    int columnHeight(int x, int z) => _columns[(x, z)]?.$1 ?? 0;
    bool occupied(int x, int y, int z) =>
        (y >= 0 && y < columnHeight(x, z)) || _cells.containsKey((x, y, z));

    void emitCell(int x, int y, int z, int color) {
      color = surfaceColor?.call(x, y, z, color) ?? color;
      for (var face = 0; face < axes.length; face++) {
        final (axis, sign) = axes[face];
        final (nx, ny, nz) = switch (axis) {
          0 => (x + sign, y, z),
          1 => (x, y + sign, z),
          _ => (x, y, z + sign),
        };
        if (occupied(nx, ny, nz)) continue;
        final (plane, u, v) = switch (axis) {
          0 => (x, y, z),
          1 => (y, z, x),
          _ => (z, x, y),
        };
        (planes[(face, plane + (sign > 0 ? 1 : 0))] ??= {})[(u, v)] = color;
      }
    }

    for (final entry in _cells.entries) {
      final (x, y, z) = entry.key;
      if (y < 0 || y >= columnHeight(x, z)) emitCell(x, y, z, entry.value);
    }
    for (final entry in _columns.entries) {
      final (x, z) = entry.key;
      final (height, shade) = entry.value;
      final lowestSide = [
        columnHeight(x - 1, z),
        columnHeight(x + 1, z),
        columnHeight(x, z - 1),
        columnHeight(x, z + 1),
      ].reduce(math.min);
      emitCell(x, 0, z, shade(0));
      for (
        var y = math.max(1, math.min(height - 1, lowestSide));
        y < height;
        y++
      ) {
        emitCell(x, y, z, shade(y));
      }
    }

    final positions = <double>[], normals = <double>[], colors = <double>[];
    final indices = <int>[];
    for (final entry in planes.entries) {
      final (face, plane) = entry.key;
      final (axis, sign) = axes[face];
      final cells = entry.value;
      // Start in ascending coordinates, so adjoining equal-color faces can
      // grow into one rectangle without dropping a visible color boundary.
      final order = cells.keys.toList()
        ..sort(
          (a, b) => a.$2 == b.$2 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
        );
      if (faceColor != null) {
        for (final (u, v) in order) {
          cells[(u, v)] = faceColor(
            axis,
            sign,
            u,
            v,
            cells[(u - 1, v)],
            cells[(u, v - 1)],
          );
        }
      }
      for (final (u, v) in order) {
        final color = cells[(u, v)];
        if (color == null) continue;
        var width = 1, height = 1;
        while (cells[(u + width, v)] == color) {
          width++;
        }
        for (;;) {
          if (!List.generate(
            width,
            (i) => cells[(u + i, v + height)] == color,
          ).every((match) => match))
            break;
          height++;
        }
        for (var j = 0; j < height; j++) {
          for (var i = 0; i < width; i++) {
            cells.remove((u + i, v + j));
          }
        }
        final base = positions.length ~/ 3;
        for (final (cu, cv) in [
          (u, v),
          (u + width, v),
          (u + width, v + height),
          (u, v + height),
        ]) {
          final (x, y, z) = switch (axis) {
            0 => (plane, cu, cv),
            1 => (cv, plane, cu),
            _ => (cu, cv, plane),
          };
          positions.addAll([
            math.min(x * size, ex) + ox,
            math.min(y * dy, ey) + oy,
            math.min(z * size, ez) + oz,
          ]);
          final (nx, ny, nz) = groundNormal != null && !(axis == 1 && sign < 0)
              ? groundNormal(x, z)
              : (
                  axis == 0 ? sign.toDouble() : 0.0,
                  axis == 1 ? sign.toDouble() : 0.0,
                  axis == 2 ? sign.toDouble() : 0.0,
                );
          normals.addAll([nx, ny, nz]);
          colors.addAll([
            voxelColor(color, 16),
            voxelColor(color, 8),
            voxelColor(color, 0),
            1,
          ]);
        }
        // Match Flutter Scene's primitive winding.
        indices.addAll(
          sign > 0
              ? [base, base + 1, base + 3, base + 3, base + 1, base + 2]
              : [base, base + 3, base + 1, base + 3, base + 2, base + 1],
        );
      }
    }
    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      normals: Float32List.fromList(normals),
      colors: Float32List.fromList(colors),
      indices: indices,
    );
  }
}
