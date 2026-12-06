import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class StatPanel extends StatelessWidget {
  final String name;
  final Color color;
  final int score;
  final int streak;
  final int topSpeed;
  final int powerHits;
  final bool isLeft;

  const StatPanel({
    super.key,
    required this.name,
    required this.color,
    required this.score,
    required this.streak,
    required this.topSpeed,
    required this.powerHits,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 130,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF080D14),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
        borderRadius: isLeft
            ? const BorderRadius.horizontal(left: Radius.circular(16))
            : const BorderRadius.horizontal(right: Radius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name.toUpperCase(),
            style: GoogleFonts.orbitron(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$score',
            style: GoogleFonts.orbitron(
              fontSize: 52,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: -2,
              shadows: [
                Shadow(color: color, blurRadius: 20),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            height: 1,
            color: Colors.white.withOpacity(0.07),
          ),
          _row('STREAK', '$streak'),
          const SizedBox(height: 9),
          _row('TOP SPEED', '$topSpeed'),
          const SizedBox(height: 9),
          _row('POWER HITS', '$powerHits'),
          Container(
            margin: const EdgeInsets.only(top: 8),
            height: 1,
            color: Colors.white.withOpacity(0.07),
          ),
          const SizedBox(height: 8),
          Text(
            'FIRST TO 7 WINS',
            textAlign: TextAlign.center,
            style: GoogleFonts.rajdhani(
              fontSize: 9,
              fontWeight: FontWeight.w500,
              letterSpacing: 2,
              color: Colors.white.withOpacity(0.2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.rajdhani(
            fontSize: 9,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.5,
            color: Colors.white.withOpacity(0.3),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.orbitron(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white.withOpacity(0.75),
          ),
        ),
      ],
    );
  }
}
