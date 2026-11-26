import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' as s;

import 'voxel_materials.dart';
import 'voxels.dart';

enum SearchProp {
  board('wood.board', '木板'),
  driftwood('wood.driftwood', '漂流木'),
  rope('rope.coarse', '粗麻繩'),
  rag('cloth.rag_piece', '舊布'),
  sheet('metal.sheet', '金屬板'),
  scrap('metal.scrap', '金屬碎片'),
  bottle('container.used_intact', '舊玻璃瓶'),
  fish('fish.raw', '鮮魚'),
  greens('food.greens', '野菜'),
  foodScrap('food.scrap', '食物碎料');

  const SearchProp(this.id, this.label);

  final String id;
  final String label;
}

s.Node buildSearchProp(SearchProp prop, s.PhysicallyBasedMaterial material) {
  final blocks = Voxels(quayPropCellSize);
  void box(int x, int y, int z, int w, int h, int d, int rgb) {
    for (var dz = 0; dz < d; dz++) {
      for (var dy = 0; dy < h; dy++) {
        for (var dx = 0; dx < w; dx++) {
          blocks.set(x + dx, y + dy, z + dz, rgb);
        }
      }
    }
  }

  switch (prop) {
    case SearchProp.board:
      box(-4, 0, -13, 8, 2, 25, 0xad8859);
      box(-4, 0, 12, 5, 2, 2, 0x795738);
      box(-3, 2, -9, 1, 1, 15, 0x886842);
      box(1, 2, -3, 2, 1, 12, 0xc19c66);
    case SearchProp.driftwood:
      for (var i = -10; i <= 10; i++) {
        box(i ~/ 5 - 2, i.abs() ~/ 7, i, 4, 3, 1, 0xa28965);
        if (i > -1) box(i ~/ 2, i ~/ 4 + 1, i, 2, 2, 1, 0xc3ae8c);
        if (i < -2) box(i ~/ 2, 1, i, 2, 2, 1, 0x80694e);
      }
    case SearchProp.rope:
      for (var z = -8; z <= 8; z++) {
        for (var x = -8; x <= 8; x++) {
          final r = math.sqrt(x * x + z * z);
          if (r < 3 || r > 8) continue;
          final coil = r.round();
          box(
            x,
            0,
            z,
            1,
            coil.isEven ? 3 : 2,
            1,
            coil.isEven ? 0xba8c48 : 0x8d6136,
          );
        }
      }
      for (var i = 0; i < 7; i++) {
        box(5 + i ~/ 2, 0, 5 + i, 2, 1, 2, 0xa6783f);
      }
    case SearchProp.rag:
      box(-7, 0, -5, 13, 2, 10, 0xb3a78d);
      box(-5, 2, -4, 3, 2, 9, 0xc7bba3);
      box(0, 2, -5, 4, 1, 9, 0x8c8375);
      box(3, 2, 1, 3, 1, 3, 0x647c87);
      for (final z in [-4, -1, 2, 4]) {
        box(-8, 0, z, 2, 1, 1, 0x94856d);
      }
    case SearchProp.sheet:
    case SearchProp.scrap:
      final large = prop == SearchProp.sheet;
      final width = large ? 18 : 10;
      final depth = large ? 20 : 11;
      for (var x = 0; x < width; x++) {
        for (var z = 0; z < depth; z++) {
          if (x + z < 3 || x > width - 4 && z > depth - 4) continue;
          final edge = x < 2 || z < 2 || x == width - 1 || z == depth - 1;
          final fold = x % (large ? 5 : 4) > 1 ? 1 : 0;
          box(
            x - width ~/ 2,
            fold,
            z - depth ~/ 2,
            1,
            1,
            1,
            edge
                ? 0x9e644b
                : fold == 0
                ? 0x657e87
                : 0x839ba3,
          );
        }
      }
    case SearchProp.bottle:
      for (var z = -8; z <= 8; z++) {
        final half = z < 0
            ? 3
            : z < 4
            ? 3 - z ~/ 2
            : z == 8
            ? 2
            : 1;
        final rgb = z <= -7
            ? 0x334621
            : z >= 7
            ? 0x7c8141
            : 0x53682f;
        box(-half, 1, z, 2 * half + 1, half + 1, 1, rgb);
        box(-half + 1, 0, z, math.max(1, 2 * half - 1), 1, 1, 0x435629);
        box(
          -half + 1,
          half + 2,
          z,
          2 * half - 1,
          1,
          1,
          z >= -5 && z <= -2 ? 0xb9ab79 : 0x83914e,
        );
      }
    case SearchProp.fish:
      for (var z = -9; z < 9; z++) {
        final width = z > 5 ? z - 5 : math.max(1, 4 - z.abs() ~/ 2);
        box(-width, 0, z, 2 * width + 1, 1, 1, 0xc3bcb0);
        box(-width + 1, 1, z, math.max(1, 2 * width - 1), 2, 1, 0x6e838d);
      }
      box(-2, 1, -7, 1, 1, 1, 0x292e2e);
      box(-3, 0, -4, 2, 1, 2, 0xab6e4b);
    case SearchProp.greens:
      for (var leaf = -2; leaf <= 2; leaf++) {
        for (var z = -5; z < 8; z++) {
          final width = z > 0 && z < 7 ? 3 : 1;
          box(
            leaf * (z + 6) ~/ 7,
            (z + 5) ~/ 5,
            z,
            width,
            1,
            1,
            z < 0
                ? 0xa0a760
                : leaf.isEven
                ? 0x526c35
                : 0x708449,
          );
        }
      }
    case SearchProp.foodScrap:
      box(-5, 0, -4, 11, 1, 8, 0x8a7358);
      box(-4, 1, -3, 4, 2, 5, 0x8c9456);
      box(1, 1, -2, 2, 2, 5, 0xb97642);
      box(-1, 2, 0, 5, 1, 2, 0xcfb388);
  }
  final finish = switch (prop) {
    SearchProp.board || SearchProp.driftwood => VoxelFinish.timber,
    SearchProp.greens => VoxelFinish.foliage,
    SearchProp.rag || SearchProp.rope => VoxelFinish.fabric,
    SearchProp.sheet || SearchProp.scrap => VoxelFinish.rust,
    SearchProp.bottle => VoxelFinish.glass,
    SearchProp.fish || SearchProp.foodScrap => VoxelFinish.iron,
  };
  return s.Node(
    name: prop.id,
    mesh: s.Mesh(
      blocks.build(
        surfaceColor: (x, y, z, rgb) => terrainShade(finish, rgb, x, y, z),
      ),
      material,
    ),
  );
}

class SearchCover {
  SearchCover(this.node, this.label, this.contents, this.openShape);
  final s.Node node;
  final String label;
  final List<s.Node> contents;
  final s.Node openShape;
  bool opened = false;

  void reveal() {
    opened = true;
    node.visible = false;
    openShape.visible = true;
    for (final item in contents) {
      item.visible = true;
    }
  }
}

s.Node buildSearchTarp(
  s.PhysicallyBasedMaterial material, {
  bool folded = false,
}) {
  final cloth = Voxels(1 / 16);
  for (var z = -7; z <= 7; z++) {
    final left = (folded ? -5 : -11) + (z + 3).abs() ~/ 4;
    final right = (folded ? 6 : 11) - (z - 2).abs() ~/ 5;
    for (var x = left; x <= right; x++) {
      if ((x == left || x == right) && (z + x) % 4 == 0) continue;
      final fold = (x + 12 + z ~/ 3) % 8;
      final height = folded
          ? (fold < 2 ? 2 : 1) - (z.abs() > 5 ? 1 : 0)
          : math.max<int>(
                  0,
                  5 -
                      math.max<int>(
                        (x - z ~/ 3 + 2).abs() - 2,
                        (z - 1).abs() - 2,
                      ),
                ) +
                (fold >= 6 && z.abs() < 6 ? 1 : 0);
      final hem = z.abs() == 7 || x == left || x == right;
      final rgb = hem
          ? 0x969079
          : fold < 2
          ? 0x42627a
          : 0x647d8a;
      cloth.set(
        x,
        height,
        z,
        terrainShade(VoxelFinish.fabric, rgb, x, height, z),
      );
      if (hem || height < 2) {
        for (var y = 0; y < height; y++) {
          cloth.set(x, y, z, 0x495f64);
        }
      }
    }
  }
  return s.Node(name: 'tarp-cover', mesh: s.Mesh(cloth.build(), material));
}
