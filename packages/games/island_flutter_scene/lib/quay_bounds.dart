import 'dart:ui';

bool quayPassable(double x, double z, double radius, List<Rect> obstacles) {
  if (x.abs() + radius > 8.5 || z + radius > 7.3 || z - radius < -11.7)
    return false;
  if (z - radius < -6.2 && x.abs() + radius > 1.65) return false;
  return !obstacles.any((r) => r.inflate(radius).contains(Offset(x, z)));
}
