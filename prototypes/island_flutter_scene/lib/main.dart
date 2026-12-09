import 'quay.dart';
import 'quay_props.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as s;
import 'package:vector_math/vector_math.dart' as v;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(
    const MaterialApp(debugShowCheckedModeBanner: false, home: Prototype()),
  );
}

class Prototype extends StatefulWidget {
  const Prototype({super.key});
  @override
  State<Prototype> createState() => _PrototypeState();
}

class _PrototypeState extends State<Prototype> with WidgetsBindingObserver {
  final scene = s.Scene();
  late final quay = Quay(scene);
  String feedback = '';
  Timer? feedbackTimer;
  v.Vector2? cartGripOffset;
  double lidProgress = 0;

  double groundEye = 0;
  v.Vector3 get eye => v.Vector3(x, groundEye + eyeHeight + jumpHeight, z);

  v.Vector3 get forward => v.Vector3(
    math.sin(yaw) * math.cos(pitch),
    math.sin(pitch),
    math.cos(yaw) * math.cos(pitch),
  );
  bool ready = false, opened = false;
  double x = 0, z = -6, yaw = 0, pitch = -0.1;
  double jumpHeight = 0, verticalSpeed = 0, eyeHeight = 1.6;
  bool crouching = false;
  Offset stick = Offset.zero;
  Offset stickStart = Offset.zero;
  DateTime last = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadScene();
  }

  Future<void> loadScene() async {
    await s.Scene.initializeStaticResources();
    await quay.build();
    if (mounted) setState(() => ready = true);
  }

  @override
  void dispose() {
    feedbackTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stick = Offset.zero;
    last = DateTime.now();
  }

  void update() {
    final now = DateTime.now();
    final dt = math.min(now.difference(last).inMicroseconds / 1000000, 0.05);
    last = now;
    if (opened && lidProgress < 1) {
      lidProgress = math.min(1, lidProgress + dt / .32);
      if (lidProgress == 1) {
        quay.lid.rotation = v.Quaternion.axisAngle(
          v.Vector3(1, 0, 0),
          math.pi / 2,
        );
        quay.finds[SearchProp.bottle]!.visible = true;
      }
    }
    verticalSpeed -= 12 * dt;
    jumpHeight += verticalSpeed * dt;
    if (jumpHeight <= 0) {
      jumpHeight = 0;
      verticalSpeed = 0;
    }
    groundEye +=
        (quay.ground.heightAt(x, z) - groundEye) * (1 - math.exp(-18 * dt));
    final targetHeight = crouching ? 0.72 : 1.6;
    eyeHeight += (targetHeight - eyeHeight) * (1 - math.exp(-10 * dt));
    final dx = stick.dx * math.cos(yaw) - stick.dy * math.sin(yaw);
    final dz = stick.dx * math.sin(yaw) + stick.dy * math.cos(yaw);
    final nx = x + dx * dt * 2.5;
    final nz = z - dz * dt * 2.5;
    if (quay.pushing) {
      if (stick == Offset.zero) return;
      final turn = stick.dx * dt * 1.35;
      final heading = quay.cartYaw + turn;
      final distance = -stick.dy * dt * 1.7;
      final cx = quay.cartX + math.sin(heading) * distance;
      final cz = quay.cartZ + math.cos(heading) * distance;
      final grip = cartGripOffset!;
      final px = cx + grip.x * math.cos(heading) + grip.y * math.sin(heading);
      final pz = cz - grip.x * math.sin(heading) + grip.y * math.cos(heading);
      // Keep the axle and the person holding the handle on the walkable route.
      if (quay.clear(px, pz, .25) &&
          quay.clear(cx, cz, .90) &&
          quay.clear((px + cx) / 2, (pz + cz) / 2, .55)) {
        x = px;
        z = pz;
        yaw += turn;
        quay.rollCart(cx, cz, heading, distance);
        if (cz < -9.6 && !quay.returned) {
          quay.returned = true;
          quay.pushing = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) showFeedback('推車已運回洞內');
          });
        }
      }
    } else if (quay.clear(nx, nz, .24) &&
        math.sqrt(math.pow(nx - quay.cartX, 2) + math.pow(nz - quay.cartZ, 2)) >
            .80) {
      x = nx;
      z = nz;
    }
  }

  void jump() {
    if (quay.pushing || jumpHeight > 0 || verticalSpeed > 0) return;
    setState(() {
      crouching = false;
      verticalSpeed = 5;
    });
  }

  void showFeedback(String message) {
    feedbackTimer?.cancel();
    setState(() => feedback = message);
    feedbackTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => feedback = '');
    });
  }

  bool belongsTo(s.Node? node, s.Node target) {
    for (var current = node; current != null; current = current.parent) {
      if (identical(current, target)) return true;
    }
    return false;
  }

  void interact() {
    if (quay.pushing) {
      quay.pushing = false;
      showFeedback('已放開推車');
      return;
    }
    // Take the nearest rendered surface, so the crate and bench really hide
    // their contents from the player until the line of sight is clear.
    final hit = scene.raycast(
      v.Ray.originDirection(eye, forward),
      maxDistance: 2.6,
    );
    final node = hit?.node;
    if (identical(node, quay.cartHandle) &&
        hit!.distance <= 1.5 &&
        jumpHeight == 0 &&
        verticalSpeed == 0) {
      final dx = x - quay.cartX, dz = z - quay.cartZ;
      final heading = quay.cartYaw;
      cartGripOffset = v.Vector2(
        dx * math.cos(heading) - dz * math.sin(heading),
        dx * math.sin(heading) + dz * math.cos(heading),
      );
      quay.pushing = true;
      crouching = false;
      quay.showCartFinds();
      showFeedback('已握住推車');
    } else if (belongsTo(node, quay.cart)) {
      showFeedback('靠近並對準推車把手');
    } else if (belongsTo(node, quay.crate) && !opened) {
      opened = true;
      showFeedback('打開木箱');
    } else {
      for (final cover in quay.covers) {
        if (!cover.opened && belongsTo(node, cover.node)) {
          cover.reveal();
          showFeedback(cover.label);
          return;
        }
      }
      for (final entry in quay.finds.entries) {
        final prop = entry.key, item = entry.value;
        if (!item.visible || !belongsTo(node, item)) continue;
        if (prop == SearchProp.rag && !crouching) break;
        quay.collected.add(prop);
        item.visible = false;
        showFeedback('拾起${prop.label}');
        return;
      }
      showFeedback('沒有碰到可互動的物件');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: s.SceneView(
              scene,
              cameraBuilder: (_) {
                update();
                final cameraEye = eye;
                return s.PerspectiveCamera(
                  position: cameraEye,
                  target: cameraEye + forward,
                );
              },
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                const Expanded(child: SizedBox.expand()),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onPanUpdate: (d) {
                      yaw += d.delta.dx * .005;
                      pitch = (pitch - d.delta.dy * .005).clamp(-1.2, 1.1);
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 30,
            bottom: 28,
            child: GestureDetector(
              onPanStart: (d) => setState(() {
                stickStart = d.localPosition;
                stick = Offset.zero;
              }),
              onPanUpdate: (d) => setState(() {
                final offset = (d.localPosition - stickStart) / 52;
                stick = offset.distance > 1 ? offset / offset.distance : offset;
              }),
              onPanEnd: (_) => setState(() => stick = Offset.zero),
              onPanCancel: () => setState(() => stick = Offset.zero),
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: Colors.black38,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white70, width: 2),
                ),
                child: Center(
                  child: Transform.translate(
                    offset: stick * 48,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: Color(0xffe3c47f),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: IgnorePointer(
              child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 20,
            child: Text(
              feedback,
              style: const TextStyle(color: Colors.white, fontSize: 20),
            ),
          ),
          Positioned(
            right: 24,
            bottom: 24,
            child: FilledButton(
              onPressed: interact,
              child: Text(quay.pushing ? '放手' : '互動'),
            ),
          ),
          Positioned(
            right: 24,
            bottom: 88,
            child: FilledButton(onPressed: jump, child: const Text('跳躍')),
          ),
          Positioned(
            right: 120,
            bottom: 24,
            child: FilledButton(
              onPressed: () => setState(() => crouching = !crouching),
              child: Text(crouching ? '站起' : '蹲下'),
            ),
          ),
        ],
      ),
    );
  }
}
