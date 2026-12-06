import 'dart:math';
import 'package:flutter/material.dart';

class Particle {
  Offset pos;
  Offset vel;
  double life;
  Color color;
  double size;
  double gravity;

  Particle({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    this.life = 1.0,
    this.gravity = 0.12,
  });

  void update() {
    pos += vel;
    vel = Offset(vel.dx * 0.96, vel.dy + gravity);
    life -= 0.028;
  }

  bool get alive => life > 0;
}

class ParticleSystem {
  final List<Particle> particles = [];

  void burst(Offset pos, Color c1, Color c2, {int count = 22}) {
    final rnd = Random();
    for (int i = 0; i < count; i++) {
      final angle = rnd.nextDouble() * pi * 2;
      final speed = 2 + rnd.nextDouble() * 7;
      particles.add(Particle(
        pos: pos,
        vel: Offset(cos(angle) * speed, sin(angle) * speed),
        color: rnd.nextBool() ? c1 : c2,
        size: 2 + rnd.nextDouble() * 4,
        gravity: 0.08 + rnd.nextDouble() * 0.12,
      ));
    }
  }

  void sparkLine(Offset a, Offset b, Color col, {int count = 8}) {
    final rnd = Random();
    for (int i = 0; i < count; i++) {
      final t = rnd.nextDouble();
      final pos = Offset.lerp(a, b, t)! +
          Offset((rnd.nextDouble() - 0.5) * 10, (rnd.nextDouble() - 0.5) * 10);
      final angle = rnd.nextDouble() * pi * 2;
      final speed = 1 + rnd.nextDouble() * 3;
      particles.add(Particle(
        pos: pos,
        vel: Offset(cos(angle) * speed, sin(angle) * speed),
        color: col,
        size: 1.5 + rnd.nextDouble() * 2,
      ));
    }
  }

  void update() {
    particles.removeWhere((p) => !p.alive);
    for (final p in particles) {
      p.update();
    }
  }

  void clear() => particles.clear();
}
