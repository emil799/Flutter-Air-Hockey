import 'dart:ui';

class Puck {
  Offset pos;
  Offset vel;
  final double radius = 14;

  Puck({required this.pos}) : vel = Offset.zero;
}
