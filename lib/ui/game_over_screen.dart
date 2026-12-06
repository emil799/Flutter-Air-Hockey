import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class GameOverScreen extends StatelessWidget {
  final bool playerWon;
  final int pScore;
  final int cpuScore;
  final VoidCallback onPlayAgain;

  const GameOverScreen({
    super.key,
    required this.playerWon,
    required this.pScore,
    required this.cpuScore,
    required this.onPlayAgain,
  });

  @override
  Widget build(BuildContext context) {
    final color = playerWon ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55);
    return Container(
      color: playerWon
          ? const Color(0xFF04060A).withOpacity(0.4)
          : const Color(0xFF140408).withOpacity(0.9),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              playerWon ? '😄' : '😢',
              style: const TextStyle(fontSize: 60),
            ),
            const SizedBox(height: 10),
            Text(
              playerWon ? 'YOU WIN' : 'CPU WINS',
              style: GoogleFonts.orbitron(
                fontSize: 52,
                fontWeight: FontWeight.w900,
                color: color,
                shadows: [Shadow(color: color, blurRadius: 30)],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              playerWon ? 'GAME · SET · MATCH' : 'BETTER LUCK NEXT TIME',
              style: GoogleFonts.rajdhani(
                fontSize: 18,
                letterSpacing: 12,
                color: Colors.white.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '$pScore – $cpuScore',
              style: GoogleFonts.orbitron(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFFC940),
                shadows: const [
                  Shadow(color: Color(0xFFFFC940), blurRadius: 20),
                ],
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: onPlayAgain,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 44, vertical: 13),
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
                  'PLAY AGAIN',
                  style: GoogleFonts.orbitron(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
