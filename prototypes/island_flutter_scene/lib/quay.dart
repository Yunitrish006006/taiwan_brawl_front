import 'quay_bounds.dart';
import 'quay_ground.dart';
import 'quay_rocks.dart';
import 'quay_props.dart';
import 'voxels.dart';
import 'voxel_materials.dart';

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_scene/scene.dart' as s;
import 'package:vector_math/vector_math.dart' as v;

class Quay {
  final s.Scene scene;
  final ground = QuayGround();
  Quay(this.scene);
  final materials = <String, s.PhysicallyBasedMaterial>{};
  final blockMaterial = s.PhysicallyBasedMaterial()..metallicFactor = 0;
  final palette = <String, int>{};
  static const finishes = {
    'timber': VoxelFinish.timber,
    'crateWood': VoxelFinish.timber,
    'cartWood': VoxelFinish.timber,
    'cartGrip': VoxelFinish.timber,
    'beam': VoxelFinish.timber,
    'slats': VoxelFinish.timber,
    'stone': VoxelFinish.stone,
    'iron': VoxelFinish.rust,
    'ironLight': VoxelFinish.rust,
    'earth': VoxelFinish.sand,
    'wet': VoxelFinish.sand,
    'canvas': VoxelFinish.fabric,
    'rag': VoxelFinish.fabric,
    'sage': VoxelFinish.foliage,
    'shoreWater': VoxelFinish.water,
    'foam': VoxelFinish.water,
    'rim': VoxelFinish.iron,
    'glass': VoxelFinish.glass,
    'brass': VoxelFinish.brass,
    'amber': VoxelFinish.glass,
    'cloud': VoxelFinish.cloud,
    'headland': VoxelFinish.stone,
    'farIsland': VoxelFinish.stone,
  };
  final obstacles = <Rect>[];
  final cart = s.Node(name: 'handcart');
  static const wheelRadius = .30;
  static const wheelHalfTrack = .55;
  final wheels = <s.Node>[];
  final wheelAngles = [0.0, 0.0];
  late s.Node cartHandle;
  final crate = s.Node(name: 'search-crate');
  late s.Node lid;
  final finds = <SearchProp, s.Node>{};
  final covers = <SearchCover>[];
  final collected = <SearchProp>{};
  final goods = <s.Node>[];
  double cartX = -1, cartZ = -2.7, cartYaw = math.pi;
  bool pushing = false, returned = false;

  s.Node part(
    String mat,
    double x,
    double y,
    double z,
    double w,
    double h,
    double d, {
    s.Node? parent,
    double? cellSize,
  }) {
    final finish = finishes[mat];
    final shape = finish == null
        ? s.CuboidGeometry(v.Vector3(w, h, d))
        : coloredBlock(
            finish,
            palette[mat]!,
            (x * 37 + y * 97 + z * 61).round(),
            w,
            h,
            d,
            cellSize:
                cellSize ??
                switch (finish) {
                  VoxelFinish.water => .32,
                  VoxelFinish.cloud => 1,
                  VoxelFinish.stone ||
                  VoxelFinish.rust ||
                  VoxelFinish.sand => 1 / 16,
                  VoxelFinish.timber =>
                    mat == 'beam' || mat == 'slats' ? 1 / 24 : quayPropCellSize,
                  _ => quayPropCellSize,
                },
          );
    final node = s.Node(
      mesh: s.Mesh(shape, finish == null ? materials[mat]! : blockMaterial),
    );
    node.position = v.Vector3(x, y, z);
    if (parent == null) {
      scene.add(node);
    } else {
      parent.add(node);
    }
    return node;
  }

  void solid(double x, double z, double w, double d) =>
      obstacles.add(Rect.fromCenter(center: Offset(x, z), width: w, height: d));

  bool clear(double x, double z, double radius) =>
      quayPassable(x, z, radius, obstacles);

  Future<void> build() async {
    for (final entry in {
      'timber': 0xb47b44,
      'crateWood': 0xc79961,
      'cartWood': 0x856042,
      'cartGrip': 0x75523b,
      'beam': 0x67452f,
      'brass': 0xdba451,
      'cloud': 0xe4edf5,
      'headland': 0x4c7274,
      'farIsland': 0x6a8993,
      'slats': 0x986136,
      'iron': 0x9e4e38,
      'ironLight': 0xc07449,
      'stone': 0x686e78,
      'earth': 0xe6bf85,
      'canvas': 0x41677c,
      'pitch': 0x181923,
      'rim': 0x3a3030,
      'sage': 0x657e3d,
      'amber': 0xffc562,
      'glass': 0x429e95,
      'rag': 0xa95649,
      'water': 0x2a809a,
      'shoreWater': 0x328ca0,
      'foam': 0x82bdb4,
      'wet': 0xcc9e69,
    }.entries) {
      final rgb = entry.value;
      palette[entry.key] = rgb;
      materials[entry.key] = s.PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..roughnessFactor = 1
        ..baseColorFactor = v.Vector4(
          voxelColor(rgb, 16),
          voxelColor(rgb, 8),
          voxelColor(rgb, 0),
          1,
        );
    }
    scene.skybox = s.Skybox(
      s.GradientSkySource(
        zenithColor: v.Vector3(.045, .28, .68),
        horizonColor: v.Vector3(.35, .64, .78),
        groundColor: v.Vector3(.035, .25, .39),
        sunDirection: v.Vector3(-.45, .75, .40),
        sunSharpness: 650,
      ),
    );
    scene.directionalLight = s.DirectionalLight(
      direction: v.Vector3(-.65, -1, .35),
      color: v.Vector3(1, .89, .72),
      intensity: 1.2,
      castsShadow: true,
      shadowCascadeCount: 1,
      shadowMaxDistance: 31,
    );
    for (final (x, z, w) in [
      (-37.0, 56.0, 19.0),
      (27.0, 48.0, 17.0),
      (52.0, -18.0, 15.0),
      (-28.0, -47.0, 18.0),
    ]) {
      part('cloud', x, 12, z, w, .8, 4);
      part('cloud', x - w * .16, 12.8, z, w * .52, .8, 3.6);
      part('cloud', x + w * .33, 11.2, z, w * .34, .8, 2.8);
    }
    // Steps read as cliffs from the pier, with a cooler silhouette behind.
    for (final (x, z, w, h, mat) in [
      (-28.0, 62.0, 28.0, 8.0, 'farIsland'),
      (26.0, 58.0, 20.0, 7.2, 'farIsland'),
      (-22.0, 42.0, 19.0, 5.4, 'headland'),
      (36.0, 34.0, 12.0, 4.2, 'headland'),
      (-44.0, -18.0, 10.0, 3.8, 'farIsland'),
    ]) {
      for (var step = 0; step < 5; step++) {
        part(
          mat,
          x - step * w * .023,
          (step + .5) * h / 5 - .12,
          z + step * .7,
          w * (1 - step * .16),
          h / 5,
          8 - step * .9,
          cellSize: .65,
        );
      }
    }
    part('water', 0, -.23, 0, 2400, .24, 2400);
    part('shoreWater', 0, -.205, 0, 48, .22, 48, cellSize: .24);
    for (final x in [-10.35, 10.35]) {
      part('wet', x, -.097, -1.8, .7, .08, 23);
      part('foam', x * 1.05, -.081, -1.8, .12, .035, 23);
    }
    for (final z in [-13.65, 10.05]) {
      part('wet', 0, -.097, z, 21.4, .08, .7);
      part('foam', 0, -.081, z + (z < 0 ? -.53 : .53), 21.5, .035, .12);
    }
    const cell = .01875;
    final blocks = Voxels(cell);
    final random = math.Random(93);
    // Keep the established terrain layout after moving sand color to its face.
    for (var i = 0; i < 1800; i++) {
      random.nextInt(1036);
      random.nextInt(1200);
      random.nextInt(4);
    }

    final rocks = QuayRocks();
    final grasses = <(double, double, bool, int)>[];
    const sideProfiles = [
      (RockProfile.broken, 1.45, 1.20, 1.25),
      (RockProfile.slab, 1.95, 1.65, .78),
      (RockProfile.spire, 1.15, 1.43, 1.92),
      (RockProfile.outcrop, 1.55, 1.90, 1.40),
      (RockProfile.slab, 1.30, 1.00, .58),
      (RockProfile.broken, 1.85, 1.55, 1.52),
    ];
    for (final side in [-1, 1]) {
      for (var i = 0; i < 11; i++) {
        final (profile, width, depth, height) =
            sideProfiles[(i + (side > 0 ? 2 : 0)) % sideProfiles.length];
        final z = -6.45 + i * 1.38 + random.nextDouble() * .20;
        final rockX = side * (8.68 + width / 2 + random.nextDouble() * .12);
        ground.accumulate(rockX, z, width, depth, .14);
        ground.accumulateEdge(
          rockX - side * width * .46,
          z - .18,
          depth * .64 + .16,
          .57 + i % 3 * .11,
          .19 + i % 3 * .035,
          alongZ: true,
        );
        rocks.add(
          profile,
          rockX,
          z,
          width,
          depth,
          height + random.nextDouble() * .23,
          variant: i + side + 1,
          mirrored: side > 0,
        );
        if (i.isEven || i % 3 == 0) {
          grasses.add((
            side * (7.42 + i % 3 * .24),
            z + .32,
            i % 4 == 0,
            31 * i + side,
          ));
        }
      }
      for (var i = 0; i < 5; i++) {
        ground.accumulate(side * (2.9 + i * 1.6), -7.7, 1.65, 1.85, .17);
        rocks.add(
          i.isEven ? RockProfile.outcrop : RockProfile.broken,
          side * (2.9 + i * 1.6),
          -7.7,
          1.65,
          1.85,
          2.6 + random.nextDouble() * .8,
          variant: i,
          mirrored: side > 0,
        );
      }
      // Tunnel walls, ceiling and back form a recess deep enough for the cart.
      part('stone', side * 2.2, 1.5, -9.4, 1.1, 3.2, 6.6, cellSize: .0625);
      ground.accumulateEdge(side * 2.18, -6.08, .74, .68, .25);
      ground.accumulateEdge(side * 1.72, -8.3, 1.45, .44, .14, alongZ: true);
    }
    // Low shore slabs frame the view, with gaps at the pier and between groups.
    for (final (profile, x, z, w, d, h) in [
      (RockProfile.slab, -7.8, 8.55, 2.2, 1.45, .70),
      (RockProfile.broken, -6.6, 9.18, 1.25, .90, .48),
      (RockProfile.outcrop, -.9, 8.75, 2.15, 1.45, 1.03),
      (RockProfile.slab, .85, 8.26, 1.55, 1.20, .46),
      (RockProfile.spire, 4.5, 8.83, 1.16, 1.2, 1.28),
      (RockProfile.broken, 5.65, 8.60, 1.88, 1.72, .82),
      (RockProfile.slab, 6.85, 9.43, 1.38, 1.0, .35),
    ]) {
      ground.accumulate(x, z, w, d, .15);
      rocks.add(
        profile,
        x,
        z,
        w,
        d,
        h,
        variant: (x * 7).abs().round(),
        mirrored: x > 0,
      );
    }
    scene.add(s.Node(mesh: s.Mesh(rocks.blocks.build(), blockMaterial)));
    part('stone', 0, 3.4, -9.3, 5, 1.0, 6.7, cellSize: .09375);
    part('pitch', 0, 1.5, -12.15, 3.5, 3.1, .22);
    for (final x in [-1.62, 1.62]) {
      part('timber', x, 1.32, -6.4, .25, 2.65, .35);
      ground.accumulateEdge(x, -6.22, .38, .43, .18);
    }
    part('timber', 0, 2.64, -6.4, 3.6, .3, .38);
    for (final x in [-.55, .55]) {
      part('timber', x, .012, -7.4, .13, .025, 8.2);
    }

    for (final px in [-6.2, 6.8]) {
      final tx = (px / cell).round();
      final tz = (6 / cell).round();
      for (var dx = -8; dx < 8; dx++) {
        for (var dz = -8; dz < 8; dz++) {
          blocks.column(
            tx + dx,
            tz + dz,
            224,
            (y) => (y + dx ~/ 2 - dz ~/ 3) % 33 < 5 ? 0x805f43 : 0xad895f,
          );
        }
      }
      for (final (dx, dz) in [
        (1, 0),
        (-1, 0),
        (0, 1),
        (0, -1),
        (1, 1),
        (-1, 1),
        (1, -1),
        (-1, -1),
      ]) {
        const length = 92;
        for (var i = 0; i <= length; i++) {
          final y = 220 - (i * i ~/ 268) ~/ 3 * 3;
          final spread = math.max(
            0,
            17 - (i - 36).abs() ~/ 3 - (i ~/ 6 % 4 == 2 ? 4 : 0),
          );
          for (var j = -spread; j <= spread; j++) {
            blocks.set(
              tx + dx * i + dz * j,
              y,
              tz + dz * i - dx * j,
              j == 0
                  ? 0x8aaa41
                  : j.abs() >= spread - 2 || (i ~/ 9 + j ~/ 7) % 5 == 2
                  ? 0x486c35
                  : 0x678e3e,
            );
            // Each three-cell height step overlaps the next band.
            for (var depth = 1; depth <= 3; depth++) {
              blocks.set(
                tx + dx * i + dz * j,
                y - depth,
                tz + dz * i - dx * j,
                0x42682d,
              );
            }
            if (dx != 0 && dz != 0) {
              for (var depth = 0; depth <= 3; depth++) {
                blocks.set(
                  tx + dx * i + dz * j - dx,
                  y - depth,
                  tz + dz * i - dx * j,
                  depth == 0 ? 0x56832f : 0x42682d,
                );
              }
            }
          }
        }
      }
      solid(px, 6, .42, .42);
      ground.accumulate(px, 6, .36, .36, .07);
    }
    grasses.addAll([
      (-6.35, 6.95, true, 301),
      (-2.4, 6.15, false, 311),
      (5.9, 6.65, true, 321),
      (4.8, 6.0, false, 331),
    ]);
    final swells = Voxels(cell);
    for (var i = 0; i < 140; i++) {
      final x = random.nextInt(2208) - 1104, z = random.nextInt(2320) - 1248;
      if (x.abs() < 576 && z > -768 && z < 608) continue;
      final length = 32 + random.nextInt(80);
      for (var j = 0; j < length; j++) {
        swells.set(x + j, -1, z, i % 3 == 0 ? 0x7ebdb6 : 0x489ead);
      }
    }
    scene.add(
      s.Node(mesh: s.Mesh(swells.build(), blockMaterial))
        ..position = v.Vector3(0, -.075, 0),
    );
    // Drift fence at the water, with a view through to the horizon.
    for (var i = 0; i <= 8; i++) {
      part('timber', -8 + i * 2, .55, 7.7, .18, 1.15, .2);
      ground.accumulate(-8 + i * 2, 7.7, .18, .2, i.isEven ? .08 : .055);
    }
    for (var i = 0; i < 8; i++) {
      part('timber', -7 + i * 2, .63, 7.7, 2, .12, .12);
    }
    // A short pier and pilings give the coast its own silhouette.
    for (var i = 0; i < 12; i++) {
      part('timber', -4.9, .31, 9.95 + i * .34, 2.1, .16, .326);
    }
    for (final x in [-5.83, -3.97]) {
      for (final z in [10.1, 11.75, 13.45]) {
        part('beam', x, .25, z, .26, 1.3, .26);
      }
    }
    for (final x in [2.0, 5.6]) {
      for (final z in [-.8, 2.6]) {
        part('beam', x, 1.55, z, .22, 3.1, .22);
        part('stone', x, .13, z, .32, .26, .32);
        solid(x, z, .22, .22);
        ground.accumulate(x, z, .32, .32, .155);
      }
    }
    for (final z in [-1.12, 2.77]) {
      part('beam', 3.8, 2.92, z, 4.5, .22, .24);
    }
    for (final x in [1.98, 5.62]) {
      part('beam', x, 2.79, .75, .20, .22, 4.28);
    }
    for (var i = 0; i < 10; i++) {
      part(
        'canvas',
        2.49 + i * .16,
        2.66,
        -1.26,
        .155,
        i % 3 == 0 ? .44 : .32,
        .085,
      );
    }
    for (var i = 0; i < 12; i++) {
      part(
        i % 3 == 0 ? 'ironLight' : 'iron',
        3.8,
        3.15 + i ~/ 4 * .12,
        -1.3 + i * .39,
        4.6,
        .16,
        .386,
      );
    }
    for (var i = 0; i < 8; i++) {
      part('slats', 2.2 + i * .46, 1.2, 2.65, .45, 2.4, .14);
    }
    solid(3.8, 2.65, 3.8, .16);
    ground.accumulate(3.8, 2.65, 3.65, .16, .19);
    for (var i = 0; i < 6; i++) {
      part('timber', 2.62 + i * .45, 1.22, .7, .44, .10, 1.4);
    }
    for (final x in [2.55, 5.05]) {
      for (final z in [.10, 1.30]) {
        part('timber', x, .6, z, .14, 1.2, .15);
        ground.accumulate(x, z, .14, .15, .07);
      }
    }
    part('slats', 3.8, .99, .015, 2.8, .38, .10);
    solid(3.8, .7, 2.8, 1.4);
    // A mending bench with a hanging lamp and a spool of fishing line.
    part('rim', 2.45, 2.59, -.65, .035, .70, .035);
    part('amber', 2.45, 2.14, -.65, .16, .25, .16);
    for (final h in [1.99, 2.29]) {
      part('rim', 2.45, h, -.65, .24, .06, .24);
    }
    part('timber', 4.65, 1.40, .92, .25, .24, .25);
    for (final height in [1.29, 1.51]) {
      part('rim', 4.65, height, .92, .33, .05, .33);
    }
    part('canvas', 3.05, 1.29, .64, .52, .04, .6);
    for (final z in [-.4, 1.1, 3.1]) {
      final x = -6.5 + (z + 1) * .43;
      part('slats', x, .69, z, .89, 1.38, .89);
      part('timber', x, .69, z, 1.05, .86, 1.05);
      for (final y in [.29, 1.09]) part('rim', x, y, z, 1.08, .11, 1.08);
      part('timber', x, 1.40, z, .91, .06, .91);
      solid(x, z, 1.1, 1.1);
      ground.accumulate(x, z, .89, .89, .18);
    }
    for (var i = 0; i < 4; i++) {
      final x = 5.7 + i % 2 * 1.2, z = 4.1 + i ~/ 2 * 1.1;
      part('slats', x, .53, z, 1.12, 1.06, 1.04);
      part('canvas', x, 1.04, z, 1.2, .13, 1.12);
      solid(x, z, 1.2, 1.12);
      ground.accumulate(x, z, 1.12, 1.04, .16);
    }
    scene.add(crate);
    for (final side in [-1, 1]) {
      for (var row = 0; row < 4; row++) {
        final y = .125 + row * .25;
        const board = 'crateWood';
        part(board, side * .65, y, 0, .12, .244, 1.08, parent: crate);
        part(board, 0, y, side * .49, 1.2, .244, .10, parent: crate);
      }
      for (final x in [-.64, .64]) {
        part('beam', x, .5, side * .554, .135, 1, .095, parent: crate);
        for (final y in [.17, .83]) {
          part('brass', x, y, side * .611, .044, .044, .024, parent: crate);
        }
      }
    }
    solid(0, 0, 1.44, 1.15);
    ground.accumulate(0, 0, 1.44, 1.12, .215);
    final hinge = s.Node(name: 'crate-lid-hinge')
      ..position = v.Vector3(0, 1.05, .56);
    crate.add(hinge);
    for (var row = 0; row < 5; row++) {
      part(
        'crateWood',
        0,
        0,
        -1.02 + row * .23,
        1.46,
        .12,
        .226,
        parent: hinge,
      );
    }
    for (final x in [-.55, .55]) {
      part('beam', x, .085, -.56, .13, .05, 1.15, parent: hinge);
    }
    lid = hinge;
    part('timber', 0, .26, 0, 1.16, .12, .86, parent: crate);
    scene.add(cart);
    part('cartWood', 0, .47, 0, .96, .13, 1.35, parent: cart);
    for (final side in [-1, 1]) {
      for (var row = 0; row < 3; row++) {
        part(
          'cartWood',
          side * .46,
          .59 + row * .16,
          0,
          .08,
          .154,
          1.32,
          parent: cart,
        );
      }
      part('cartWood', side * .39, .67, -.89, .09, .09, .9, parent: cart);
      final wheel = s.Node(name: 'wheel')
        ..position = v.Vector3(side * wheelHalfTrack, wheelRadius, 0);
      cart.add(wheel);
      wheels.add(wheel);
      const treadCell = .0075;
      final tread = Voxels(treadCell);
      for (var wy = -40; wy < 40; wy++) {
        for (var wz = -40; wz < 40; wz++) {
          final radiusSquared = (wy + .5) * (wy + .5) + (wz + .5) * (wz + .5);
          if (radiusSquared > 1600) continue;
          for (var wx = -8; wx < 8; wx++) {
            tread.set(wx, wy, wz, radiusSquared > 1008 ? 0x3a3030 : 0x996441);
          }
        }
      }
      wheel.add(
        s.Node(
          mesh: s.Mesh(
            tread.build(
              surfaceColor: (x, y, z, rgb) => terrainShade(
                rgb == 0x3a3030 ? VoxelFinish.iron : VoxelFinish.timber,
                rgb,
                (x / 5).floor(),
                (y / 5).floor(),
                (z / 5).floor(),
              ),
            ),
            blockMaterial,
          ),
        ),
      );
      part('timber', side * .072, .15, 0, .036, .10, .10, parent: wheel);
      part('iron', side * .081, 0, 0, .035, .13, .13, parent: wheel);
    }
    part('rim', 0, wheelRadius, 0, 1.10, .075, .075, parent: cart);
    part('timber', 0, .36, 0, .95, .15, .21, parent: cart);
    cartHandle = part('cartGrip', 0, .68, -1.32, .89, .10, .10, parent: cart);
    addCartShadow();
    buildSearchProps();
    for (final (x, z, dense, seed) in grasses) {
      addGrass(blocks, x, z, ground: ground, dense: dense, seed: seed);
    }
    final land = s.Node(
      mesh: s.Mesh(
        blocks.build(
          surfaceColor: (x, y, z, rgb) => terrainShade(
            switch (rgb) {
              0x805f43 || 0xad895f => VoxelFinish.timber,
              _ when (rgb >> 8 & 255) - (rgb >> 16 & 255) > 10 =>
                VoxelFinish.foliage,
              _ => VoxelFinish.stone,
            },
            rgb,
            x >> 2,
            y >> 2,
            z >> 2,
          ),
        ),
        blockMaterial,
      ),
    );
    land.position = v.Vector3(0, .009, 0);
    scene.add(land);
    scene.add(s.Node(mesh: s.Mesh(ground.buildSand(), blockMaterial)));
    placeCart(cartX, cartZ, cartYaw);
  }

  void buildSearchProps() {
    s.Node place(
      SearchProp prop,
      double x,
      double z,
      double y,
      double yaw, {
      bool visible = true,
    }) {
      final node = buildSearchProp(prop, blockMaterial)
        ..position = v.Vector3(x, y, z)
        ..rotation = v.Quaternion.axisAngle(v.Vector3(0, 1, 0), yaw)
        ..visible = visible;
      finds[prop] = node;
      scene.add(node);
      return node;
    }

    place(SearchProp.bottle, 0, .08, .32, .38, visible: false);
    place(SearchProp.rag, 3.7, .63, .10, -.2);
    place(
      SearchProp.board,
      -4.4,
      -1.64,
      ground.heightAt(-4.4, -1.64) - .02,
      .6,
    );
    place(SearchProp.driftwood, -5.1, 3.85, ground.heightAt(-5.1, 3.85), -.65);

    const tx = -3.25, tz = .8;
    final tarpHeight = ground.heightAt(tx, tz);
    final tarp = buildSearchTarp(blockMaterial)
      ..position = v.Vector3(tx, tarpHeight, tz);
    final foldedTarp = buildSearchTarp(blockMaterial, folded: true)
      ..position = v.Vector3(tx - .94, ground.heightAt(tx - .94, tz), tz)
      ..visible = false;
    scene.add(tarp);
    scene.add(foldedTarp);
    covers.add(
      SearchCover(tarp, '掀開帆布', [
        place(
          SearchProp.sheet,
          tx - .18,
          tz + .03,
          tarpHeight,
          -.27,
          visible: false,
        ),
        place(
          SearchProp.scrap,
          tx + .36,
          tz - .08,
          tarpHeight,
          .64,
          visible: false,
        ),
      ], foldedTarp),
    );

    const gx = -1.9, gz = 4.8;
    final tuftCells = Voxels(.01875);
    addGrass(tuftCells, gx, gz, ground: ground, dense: true, seed: 433);
    final tuft = s.Node(
      name: 'search-grass',
      mesh: s.Mesh(tuftCells.build(), blockMaterial),
    );
    final partedCells = Voxels(tuftCells.size);
    addGrass(
      partedCells,
      gx - .34,
      gz,
      ground: ground,
      dense: false,
      seed: 433,
    );
    addGrass(
      partedCells,
      gx + .36,
      gz + .12,
      ground: ground,
      dense: false,
      seed: 437,
    );
    final partedTuft = s.Node(mesh: s.Mesh(partedCells.build(), blockMaterial))
      ..visible = false;
    scene.add(tuft);
    scene.add(partedTuft);
    covers.add(
      SearchCover(tuft, '撥開草叢', [
        place(
          SearchProp.rope,
          gx,
          gz,
          ground.heightAt(gx, gz),
          .22,
          visible: false,
        ),
      ], partedTuft),
    );

    place(SearchProp.fish, 5.62, 4.15, 1.105, 1.2);
    place(SearchProp.greens, 6.93, 4.1, 1.105, -.48);
    place(SearchProp.foodScrap, 5.7, 5.16, 1.105, .16);
  }

  void showCartFinds() {
    for (final prop in collected.skip(goods.length).take(4 - goods.length)) {
      final index = goods.length;
      final load = buildSearchProp(prop, blockMaterial)
        ..position = v.Vector3(
          index.isEven ? -.21 : .22,
          .54,
          index < 2 ? -.25 : .26,
        )
        ..scale = v.Vector3.all(.62);
      cart.add(load);
      goods.add(load);
    }
  }

  late s.Node cartShadow;
  void addCartShadow() {
    final material = s.UnlitMaterial()
      ..baseColorFactor = v.Vector4(.12, .09, .15, .32)
      ..alphaMode = s.AlphaMode.blend;
    final shadow =
        s.Node(
            mesh: s.Mesh(s.PlaneGeometry(width: 1.57, depth: 1.85), material),
          )
          ..position = v.Vector3(0, .006, 0)
          ..raycastable = false
          ..castsShadows = false;
    cartShadow = shadow;
    cart.add(shadow);
  }

  void rollCart(double x, double z, double yaw, double distance) {
    final turn = yaw - cartYaw;
    for (var i = 0; i < wheels.length; i++) {
      final trackOffset = i == 0 ? -wheelHalfTrack : wheelHalfTrack;
      wheelAngles[i] =
          (wheelAngles[i] + (distance - turn * trackOffset) / wheelRadius) %
          (2 * math.pi);
      wheels[i].rotation = v.Quaternion.axisAngle(
        v.Vector3(1, 0, 0),
        (wheelAngles[i] / (math.pi / 2)).round() * (math.pi / 2),
      );
    }
    placeCart(x, z, yaw);
  }

  void placeCart(double x, double z, double yaw) {
    cartX = x;
    cartZ = z;
    cartYaw = yaw;
    final dx = math.cos(yaw) * wheelHalfTrack;
    final dz = -math.sin(yaw) * wheelHalfTrack;
    final left = ground.heightAt(x - dx, z - dz);
    final right = ground.heightAt(x + dx, z + dz);
    final height = (left + right) / 2;
    final tilt = math.atan2(right - left, 2 * wheelHalfTrack);
    cart.position = v.Vector3(x, height, z);
    cart.rotation =
        v.Quaternion.axisAngle(v.Vector3(0, 1, 0), yaw) *
        v.Quaternion.axisAngle(v.Vector3(0, 0, 1), tilt);
    cartShadow.visible =
        left == right &&
        height == ground.heightAt(x, z) &&
        height ==
            ground.heightAt(x + math.sin(yaw) * .85, z + math.cos(yaw) * .85) &&
        height ==
            ground.heightAt(x - math.sin(yaw) * .85, z - math.cos(yaw) * .85);
  }
}
