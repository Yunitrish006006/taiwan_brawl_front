import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart' as scene;
import 'package:vector_math/vector_math.dart';

/// Object-space projection keeps texture scale fixed as objects move and turn.
const quayPixelsPerMetre = 32.0;

const _pixelSampling = scene.TextureSampling(
  magFilter: gpu.MinMagFilter.nearest,
  minFilter: gpu.MinMagFilter.nearest,
  mipFilter: gpu.MipFilter.nearest,
);

class QuayTile {
  const QuayTile(this.texture, this.width, this.height);

  final scene.Texture2D texture;
  final int width, height;

  static Future<QuayTile> load(String name) async {
    final bytes = await rootBundle.load('packages/island_flutter_scene/assets/quay/$name.jpg');
    final buffer = await ui.ImmutableBuffer.fromUint8List(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final shortest = math.min(descriptor.width, descriptor.height);
      final scale = (name == 'earth' ? 192 : 32) / shortest;
      final codec = await descriptor.instantiateCodec(
        targetWidth: (descriptor.width * scale).round(),
        targetHeight: (descriptor.height * scale).round(),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final texture = await scene.Texture2D.fromImage(
            image,
            sampling: _pixelSampling,
            opaque: true,
          );
          return QuayTile(texture, image.width, image.height);
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  static QuayTile color(ui.Color color, {int variation = 7}) {
    const size = 32;
    final pixels = Uint8List(size * size * 4);
    final random = math.Random(53);
    for (var i = 0; i < pixels.length; i += 4) {
      final shade = random.nextInt(variation + 1) - variation ~/ 2;
      pixels[i] = ((color.r * 255).round() + shade).clamp(0, 255);
      pixels[i + 1] = ((color.g * 255).round() + shade).clamp(0, 255);
      pixels[i + 2] = ((color.b * 255).round() + shade).clamp(0, 255);
      pixels[i + 3] = 255;
    }
    return QuayTile(
      scene.Texture2D.fromPixels(pixels, size, size, sampling: _pixelSampling),
      size,
      size,
    );
  }

  static QuayTile sea() {
    const size = 128;
    final pixels = Uint8List(size * size * 4);
    const water = [34, 137, 163];
    const ripples = [59, 164, 181];
    const crests = [97, 186, 195];
    void paint(int x, int y, List<int> rgb) {
      final i = ((y % size) * size + (x % size)) * 4;
      pixels.setRange(i, i + 3, rgb);
      pixels[i + 3] = 255;
    }

    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        paint(x, y, water);
      }
    }
    final random = math.Random(91);
    for (var i = 0; i < 180; i++) {
      final x = random.nextInt(size);
      final y = random.nextInt(size);
      final length = 4 + random.nextInt(18);
      final color = i % 7 == 0 ? crests : ripples;
      for (var j = 0; j < length; j++) {
        paint(x + j, y + j ~/ 8, color);
      }
    }
    return QuayTile(
      scene.Texture2D.fromPixels(pixels, size, size, sampling: _pixelSampling),
      size,
      size,
    );
  }

  scene.MeshGeometry applyTo(scene.Geometry geometry, Vector3 scale) {
    final mesh = geometry.extractMeshData();
    final positions = <double>[];
    final texCoords = <double>[];
    final normals = <double>[];
    Vector3 scaled(Vector3 vertex) =>
        Vector3(vertex.x * scale.x, vertex.y * scale.y, vertex.z * scale.z);

    for (final triangle in mesh.triangles) {
      final a = scaled(triangle.pa);
      final b = scaled(triangle.pb);
      final c = scaled(triangle.pc);
      final normal = (b - a).cross(c - a)..normalize();
      final axis = normal.y.abs() > .99 ? Vector3(0, 0, 1) : Vector3(0, 1, 0);
      final u = axis.cross(normal)..normalize();
      final v = normal.cross(u)..normalize();
      final indices = [triangle.a, triangle.b, triangle.c];
      final vertices = [a, b, c];
      for (var i = 0; i < 3; i++) {
        final p = vertices[i];
        positions.addAll([p.x, p.y, p.z]);
        texCoords.addAll([
          p.dot(u) * quayPixelsPerMetre / width,
          -p.dot(v) * quayPixelsPerMetre / height,
        ]);
        final source = mesh.normals;
        final index = 3 * indices[i];
        final n =
            source == null
                  ? normal
                  : Vector3(
                      source[index] / scale.x,
                      source[index + 1] / scale.y,
                      source[index + 2] / scale.z,
                    )
              ..normalize();
        normals.addAll([n.x, n.y, n.z]);
      }
    }
    return scene.MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      normals: Float32List.fromList(normals),
      texCoords: Float32List.fromList(texCoords),
    );
  }
}
