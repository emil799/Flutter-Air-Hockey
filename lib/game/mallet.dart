import 'dart:ui';

class Mallet {
  Offset pos;
  Offset target;
  Offset prevPos;
  Offset vel;
  final double radius = 48;

  Mallet({required this.pos})
      : target = pos,
        prevPos = pos,
        vel = Offset.zero;

  void updateVel() {
    vel = pos - prevPos;
    prevPos = pos;
  }
}
