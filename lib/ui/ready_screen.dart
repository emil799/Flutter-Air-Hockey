import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ReadyScreen extends StatelessWidget {
  final VoidCallback onStart;

  const ReadyScreen({super.key, required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF04060A).withOpacity(0.4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'NEON',
              style: GoogleFonts.orbitron(
                fontSize: 64,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                height: 0.9,
              ),
            ),
            Text(
              'HOCKEY',
              style: GoogleFonts.orbitron(
                fontSize: 64,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF00D4FF),
                height: 0.9,
                shadows: [
                  const Shadow(color: Color(0xFF00D4FF), blurRadius: 30),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'FIRST TO 7 WINS',
              style: GoogleFonts.rajdhani(
                fontSize: 12,
                letterSpacing: 10,
                color: const Color(0xFFFFC940),
              ),
            ),
            const SizedBox(height: 32),
            _NeonButton(label: 'START GAME', onTap: onStart),
            const SizedBox(height: 24),
            Text(
              'CREATED BY EMIL MEDAROV BASED ON ANOTHER PROJECT',
              style: GoogleFonts.rajdhani(
                fontSize: 11,
                letterSpacing: 2,
                color: Colors.white.withOpacity(0.22),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NeonButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _NeonButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFF00D4FF),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00D4FF).withOpacity(0.5),
              blurRadius: 30,
            ),
          ],
        ),
        child: Text(
          label,
          style: GoogleFonts.orbitron(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 4,
            color: Colors.black,
          ),
        ),
      ),
    );
  }
}
