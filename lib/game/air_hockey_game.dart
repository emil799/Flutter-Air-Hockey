import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import '../ui/stat_panel.dart';
import '../ui/ready_screen.dart';
import '../ui/game_over_screen.dart';
import 'puck.dart';
import 'mallet.dart';
import 'particles.dart';
import 'audio_manager.dart';

// ── Game constants ──
const double kTableX = 30;
const double kTableY = 30;
const double kTableW = 700;
const double kTableH = 460;
const double kCX = kTableX + kTableW / 2;
const double kCY = kTableY + kTableH / 2;
const double kGoalW = 160;
const double kGoalDepth = 20;
const double kGoalY1 = kCY - kGoalW / 2;
const double kGoalY2 = kCY + kGoalW / 2;
const int kMaxScore = 7;
const double kFriction = 0.995;
const double kWallBounce = 0.82;
const double kCpuSpeed = 4.6;
const double kCpuReact = 0.62;
const double kCpuErrorY = 26;
const double kCpuMistakeChance = 0.018;

enum GameState { title, play, goal, over }

class AirHockeyGame extends StatefulWidget {
  const AirHockeyGame({super.key});

  @override
  State<AirHockeyGame> createState() => _AirHockeyGameState();
}

class _AirHockeyGameState extends State<AirHockeyGame>
    with SingleTickerProviderStateMixin {
  late Ticker _ticker;
  Duration _lastTick = Duration.zero;

  // ── Game state ──
  GameState _state = GameState.title;
  int _tick = 0;
  double _shakeX = 0, _shakeY = 0, _shakeAmt = 0;
  int _goalFlash = 0;
  String _goalWho = '';
  double _goalMsgScale = 0;
  double _puckSpeedMult = 1.0;
  int _lastSpeedUpAt = 0;
  String _speedUpMsg = '';
  int _speedUpTimer = 0;

  // ── Scores ──
  final _score = {'p': 0, 'cpu': 0};
  final _stats = {
    'p': {
      'goals': 0,
      'streak': 0,
      'bestStreak': 0,
      'topSpeed': 0,
      'powerHits': 0
    },
    'cpu': {
      'goals': 0,
      'streak': 0,
      'bestStreak': 0,
      'topSpeed': 0,
      'powerHits': 0
    },
  };

  // ── Entities ──
  late Puck _puck;
  late Mallet _player;
  late Mallet _cpu;
  final _trail = <Map<String, dynamic>>[];
  final _particles = ParticleSystem();

  // ── CPU state ──
  int _cpuMistakeTimer = 0;
  double _cpuErrorY = 0;
  int _cpuHitCool = 0;

  // ── Input ──
  Offset _rawPointer = Offset(kTableX + 130, kCY);
  Offset _prevRawPointer = Offset(kTableX + 130, kCY);
  Offset _mouseVel = Offset.zero;

  // ── Slo-mo ──
  bool _sloMo = false;
  double _sloMoAlpha = 0;

  @override
  void initState() {
    super.initState();
    _puck = Puck(pos: const Offset(kCX, kCY));
    _player = Mallet(pos: const Offset(kTableX + 130, kCY));
    _cpu = Mallet(pos: const Offset(kTableX + kTableW - 130, kCY));
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    _lastTick = elapsed;
    _tick++;
    _update();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════
  //  UPDATE LOGIC
  // ══════════════════════════════════════

  void _update() {
    if (_sloMo) {
      _sloMoAlpha = min(_sloMoAlpha + 0.055, 1);
    } else {
      _sloMoAlpha = max(_sloMoAlpha - 0.07, 0);
    }

    if (_shakeAmt > 0.3) {
      _shakeX = (Random().nextDouble() - 0.5) * _shakeAmt * 2;
      _shakeY = (Random().nextDouble() - 0.5) * _shakeAmt * 2;
      _shakeAmt *= 0.72;
    } else {
      _shakeX = 0;
      _shakeY = 0;
      _shakeAmt = 0;
    }

    final timeScale = _sloMo ? 0.55 : 1.0;

    if (_state == GameState.play || _state == GameState.goal) {
      _updatePlayer(timeScale);
      _updateCPU(timeScale);
      _updatePuck(timeScale);
      _particles.update();
    }

    if (_goalFlash > 0) {
      _goalFlash--;
      _goalMsgScale = min(1.0, _goalMsgScale + 0.04);
    }

    if (_speedUpTimer > 0) _speedUpTimer--;
  }

  void _updatePlayer(double ts) {
    final dx = _rawPointer.dx - _prevRawPointer.dx;
    final dy = _rawPointer.dy - _prevRawPointer.dy;
    _mouseVel = Offset(
      _mouseVel.dx * 0.4 + dx * 0.6,
      _mouseVel.dy * 0.4 + dy * 0.6,
    );
    _prevRawPointer = _rawPointer;

    if (ts == 1.0) {
      _player.pos = _rawPointer;
    } else {
      _player.pos += (_rawPointer - _player.pos) * ts * 0.3;
      _player.pos = Offset(
        _player.pos.dx.clamp(kTableX + _player.radius + 2, kCX - 10),
        _player.pos.dy.clamp(kTableY + _player.radius + 2,
            kTableY + kTableH - _player.radius - 2),
      );
    }
    _player.vel = _mouseVel * ts;
  }

  void _updateCPU(double ts) {
    final halfW = kTableX + kTableW / 2;
    final homeX = kTableX + kTableW - 110;
    final minX = halfW + 10;
    final maxX = kTableX + kTableW - _cpu.radius - 2;
    final minY = kTableY + _cpu.radius + 2;
    final maxY = kTableY + kTableH - _cpu.radius - 2;

    final rnd = Random();
    if (rnd.nextDouble() < kCpuMistakeChance &&
        _cpuMistakeTimer == 0 &&
        _puck.vel.dx > 0) {
      _cpuMistakeTimer = 42;
      _cpuErrorY = (rnd.nextDouble() - 0.5) * kCpuErrorY * 2;
    }
    if (_cpuMistakeTimer > 0) _cpuMistakeTimer--;
    if (_cpuHitCool > 0) _cpuHitCool--;

    final err = _cpuMistakeTimer > 0 ? _cpuErrorY : 0.0;
    final puckOnMySide = _puck.pos.dx > halfW;
    final puckHeadingToMe = _puck.vel.dx > 0;

    final nearTopWall = _cpu.pos.dy < minY + 20;
    final nearBottomWall = _cpu.pos.dy > maxY - 20;
    final nearSideWall = _cpu.pos.dx > maxX - 20;
    final cornered = (nearTopWall || nearBottomWall) && nearSideWall;
    final farFromHome = (_cpu.pos - Offset(homeX, kCY)).distance > 150;

    Offset target;
    if (cornered || (farFromHome && !puckHeadingToMe)) {
      target = Offset(homeX, kCY);
    } else if (puckOnMySide && puckHeadingToMe) {
      final frames = max(
          1.0, min((_cpu.pos.dx - _puck.pos.dx) / max(0.5, _puck.vel.dx), 60));
      target = Offset(
        (_puck.pos.dx + _puck.vel.dx * frames * kCpuReact).clamp(minX, maxX),
        (_puck.pos.dy + _puck.vel.dy * frames * kCpuReact + err)
            .clamp(minY, maxY),
      );
    } else if (puckOnMySide) {
      target = Offset(
        (_puck.pos.dx - 8).clamp(minX, maxX - 30),
        (_puck.pos.dy + err).clamp(minY, maxY),
      );
    } else {
      target = Offset(
        homeX,
        (_puck.pos.dy * 0.5 + kCY * 0.5 + err * 0.3).clamp(minY, maxY),
      );
    }

    final prev = _cpu.pos;
    final diff = target - _cpu.pos;
    final dist = diff.distance;
    if (dist > 0.1) {
      final step = min(dist, kCpuSpeed * ts);
      _cpu.pos += (diff / dist) * step;
    }
    _cpu.pos = Offset(
      _cpu.pos.dx.clamp(minX, maxX),
      _cpu.pos.dy.clamp(minY, maxY),
    );
    _cpu.vel = _cpu.pos - prev;
  }

  void _updatePuck(double ts) {
    if (_state != GameState.play) return;

    final spd = _puck.vel.distance;

    _trail.add({'pos': _puck.pos, 'spd': spd});
    if (_trail.length > 18) _trail.removeAt(0);

    final rnd = Random();
    if (spd < 0.8) {
      _puck.vel += Offset(
        (rnd.nextDouble() - 0.5) * 0.18,
        (rnd.nextDouble() - 0.5) * 0.18,
      );
    } else if (spd < 2.5) {
      _puck.vel += Offset(
        (rnd.nextDouble() - 0.5) * 0.06,
        (rnd.nextDouble() - 0.5) * 0.06,
      );
    }

    // Scale velocity with timeScale for slo-mo
    _puck.pos += _puck.vel * ts;
    _puck.vel *= kFriction;

    // Wall collisions
    if (_puck.pos.dy - _puck.radius < kTableY) {
      _puck.pos = Offset(_puck.pos.dx, kTableY + _puck.radius);
      _puck.vel = Offset(_puck.vel.dx, _puck.vel.dy.abs() * kWallBounce);
      _particles.sparkLine(
        Offset(_puck.pos.dx - 20, kTableY),
        Offset(_puck.pos.dx + 20, kTableY),
        const Color(0xFF00D4FF),
      );
    }
    if (_puck.pos.dy + _puck.radius > kTableY + kTableH) {
      _puck.pos = Offset(_puck.pos.dx, kTableY + kTableH - _puck.radius);
      _puck.vel = Offset(_puck.vel.dx, -_puck.vel.dy.abs() * kWallBounce);
      _particles.sparkLine(
        Offset(_puck.pos.dx - 20, kTableY + kTableH),
        Offset(_puck.pos.dx + 20, kTableY + kTableH),
        const Color(0xFF00D4FF),
      );
    }

    // Left goal (CPU scores)
    if (_puck.pos.dx - _puck.radius < kTableX) {
      if (_puck.pos.dy > kGoalY1 && _puck.pos.dy < kGoalY2) {
        _goalScored('cpu');
        return;
      }
      _puck.pos = Offset(kTableX + _puck.radius, _puck.pos.dy);
      _puck.vel = Offset(_puck.vel.dx.abs() * kWallBounce, _puck.vel.dy);
      _particles.sparkLine(
        Offset(kTableX, _puck.pos.dy - 20),
        Offset(kTableX, _puck.pos.dy + 20),
        const Color(0xFFFF2D55),
      );
    }

    // Right goal (player scores)
    if (_puck.pos.dx + _puck.radius > kTableX + kTableW) {
      if (_puck.pos.dy > kGoalY1 && _puck.pos.dy < kGoalY2) {
        _goalScored('p');
        return;
      }
      _puck.pos = Offset(kTableX + kTableW - _puck.radius, _puck.pos.dy);
      _puck.vel = Offset(-_puck.vel.dx.abs() * kWallBounce, _puck.vel.dy);
      _particles.sparkLine(
        Offset(kTableX + kTableW, _puck.pos.dy - 20),
        Offset(kTableX + kTableW, _puck.pos.dy + 20),
        const Color(0xFFFF2D55),
      );
    }

    _collideMallet(_player, true);
    _collideMallet(_cpu, false);
  }

  void _collideMallet(Mallet mallet, bool isPlayer) {
    final diff = _puck.pos - mallet.pos;
    final dist = diff.distance;
    final minDist = _puck.radius + mallet.radius;
    if (dist >= minDist || dist < 0.01) return;

    if (!isPlayer && _cpuHitCool > 0) {
      _puck.pos = mallet.pos + (diff / dist) * minDist;
      return;
    }

    final n = diff / dist;
    _puck.pos = mallet.pos + n * minDist;

    final mvel = isPlayer ? _player.vel * 1.8 : mallet.vel;
    final relVel = _puck.vel - mvel;
    final dot = relVel.dx * n.dx + relVel.dy * n.dy;
    if (dot >= 0) return;

    final restitution = isPlayer ? 1.3 : 1.1;
    final impulse = -(1 + restitution) * dot;
    _puck.vel += n * impulse;

    final spd = _puck.vel.distance;
    final cap = (isPlayer ? 20.0 : 16.0) * _puckSpeedMult;
    if (spd > cap) _puck.vel = (_puck.vel / spd) * cap;

    if (!isPlayer) _cpuHitCool = 20;

    final who = isPlayer ? 'p' : 'cpu';
    final mphSpd = (spd * 4).round();
    if (mphSpd > (_stats[who]!['topSpeed'] as int)) {
      _stats[who]!['topSpeed'] = mphSpd;
    }
    if (spd > 14)
      _stats[who]!['powerHits'] = (_stats[who]!['powerHits'] as int) + 1;

    if (spd > 3) {
      final col = isPlayer ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55);
      _particles.burst(_puck.pos, col, Colors.white,
          count: (spd * 1.5).toInt());
      if (spd > 19) _shakeAmt = max(_shakeAmt, min((spd - 19) * 0.4, 3));
    }
    AudioManager.hit(spd);
  }

  void _goalScored(String who) {
    if (_state != GameState.play) return;
    _state = GameState.goal;
    _goalWho = who;
    _goalFlash = 160;
    _goalMsgScale = 0;

    _stats[who]!['goals'] = (_stats[who]!['goals'] as int) + 1;
    _stats[who]!['streak'] = (_stats[who]!['streak'] as int) + 1;
    final st = _stats[who]!['streak'] as int;
    if (st > (_stats[who]!['bestStreak'] as int)) {
      _stats[who]!['bestStreak'] = st;
    }
    final other = who == 'p' ? 'cpu' : 'p';
    _stats[other]!['streak'] = 0;

    _score[who] = (_score[who] ?? 0) + 1;

    final totalGoals = (_score['p'] ?? 0) + (_score['cpu'] ?? 0);
    if (totalGoals % 2 == 0 && totalGoals > _lastSpeedUpAt) {
      _lastSpeedUpAt = totalGoals;
      _puckSpeedMult = min(_puckSpeedMult + 0.14, 2.0);
      final msgs = [
        'SPEEDING UP!',
        'FASTER!!',
        'KICK IT UP!',
        'NO MERCY!',
        'LIGHT SPEED!',
        'HOLD ON!!'
      ];
      _speedUpMsg = msgs[min(totalGoals ~/ 2 - 1, msgs.length - 1)];
      _speedUpTimer = 130;
    }

    if (who == 'p') {
      _particles.burst(
          Offset(kTableX, kCY), const Color(0xFF00D4FF), Colors.white,
          count: 40);
    } else {
      _particles.burst(
          Offset(kTableX + kTableW, kCY), const Color(0xFFFF2D55), Colors.white,
          count: 40);
    }
    _particles.burst(_puck.pos, const Color(0xFFFFC940), Colors.white,
        count: 30);
    _shakeAmt = 8;
    AudioManager.goal();

    final newP = _score['p']!;
    final newCPU = _score['cpu']!;
    if ((newP == kMaxScore - 1 || newCPU == kMaxScore - 1) && !_sloMo) {
      _sloMo = true;
    }

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      if ((_score['p'] ?? 0) >= kMaxScore ||
          (_score['cpu'] ?? 0) >= kMaxScore) {
        _state = GameState.over;
        AudioManager.victory();
        setState(() {});
      } else {
        _resetRound(who == 'p' ? 'cpu' : 'p');
        _state = GameState.play;
        setState(() {});
      }
    });
  }

  void _resetRound(String server) {
    _trail.clear();
    _puck.pos = const Offset(kCX, kCY);
    final rnd = Random();
    if (server == 'p') {
      _puck.vel = Offset(
        -(3.5 + rnd.nextDouble() * 1.5) * _puckSpeedMult,
        (rnd.nextDouble() - 0.5) * 3.5 * _puckSpeedMult,
      );
    } else {
      _puck.vel = Offset(
        (3.5 + rnd.nextDouble() * 1.5) * _puckSpeedMult,
        (rnd.nextDouble() - 0.5) * 3.5 * _puckSpeedMult,
      );
    }
    _player.pos = Offset(kTableX + 120, kCY);
    _player.prevPos = _player.pos;
    _player.vel = Offset.zero;
    _cpu.pos = Offset(kTableX + kTableW - 120, kCY);
    _cpu.prevPos = _cpu.pos;
    _cpu.vel = Offset.zero;
    _cpuMistakeTimer = 0;
  }

  void _startGame() {
    _score['p'] = 0;
    _score['cpu'] = 0;
    for (final k in _stats.keys) {
      _stats[k] = {
        'goals': 0,
        'streak': 0,
        'bestStreak': 0,
        'topSpeed': 0,
        'powerHits': 0
      };
    }
    _puckSpeedMult = 1.0;
    _lastSpeedUpAt = 0;
    _speedUpMsg = '';
    _speedUpTimer = 0;
    _sloMo = false;
    _sloMoAlpha = 0;
    _particles.clear();
    _resetRound('p');
    _state = GameState.play;
    setState(() {});
  }

  // ══════════════════════════════════════
  //  RENDERING
  // ══════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF04060A),
      body: SafeArea(
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1020,
              height: 520,
              child: Stack(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatPanel(
                        name: 'YOU',
                        color: const Color(0xFF00D4FF),
                        score: _score['p'] ?? 0,
                        streak: _stats['p']!['bestStreak'] as int,
                        topSpeed: _stats['p']!['topSpeed'] as int,
                        powerHits: _stats['p']!['powerHits'] as int,
                        isLeft: true,
                      ),
                      _buildArena(),
                      StatPanel(
                        name: 'OPPONENT',
                        color: const Color(0xFFFF2D55),
                        score: _score['cpu'] ?? 0,
                        streak: _stats['cpu']!['bestStreak'] as int,
                        topSpeed: _stats['cpu']!['topSpeed'] as int,
                        powerHits: _stats['cpu']!['powerHits'] as int,
                        isLeft: false,
                      ),
                    ],
                  ),
                  if (_state == GameState.title)
                    Positioned.fill(
                      child: ReadyScreen(onStart: _startGame),
                    ),
                  if (_state == GameState.over)
                    Positioned.fill(
                      child: GameOverScreen(
                        playerWon: (_score['p'] ?? 0) >= kMaxScore,
                        pScore: _score['p'] ?? 0,
                        cpuScore: _score['cpu'] ?? 0,
                        onPlayAgain: _startGame,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArena() {
    return Container(
      width: 760,
      height: 520,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00D4FF).withOpacity(0.2),
            blurRadius: 2,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: const Color(0xFF00D4FF).withOpacity(0.1),
            blurRadius: 50,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.8),
            blurRadius: 70,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: GestureDetector(
          onPanStart: _handlePanStart,
          onPanUpdate: _handlePan,
          child: CustomPaint(
            painter: _GamePainter(
              puck: _puck,
              player: _player,
              cpu: _cpu,
              trail: _trail,
              particles: _particles,
              state: _state,
              tick: _tick,
              shakeX: _shakeX,
              shakeY: _shakeY,
              goalFlash: _goalFlash,
              goalWho: _goalWho,
              goalMsgScale: _goalMsgScale,
              sloMoAlpha: _sloMoAlpha,
              speedUpMsg: _speedUpMsg,
              speedUpTimer: _speedUpTimer,
            ),
            size: const Size(760, 520),
          ),
        ),
      ),
    );
  }

  void _handlePanStart(DragStartDetails details) {
    if (_state != GameState.play) return;
    _setPointer(details.localPosition);
  }

  void _handlePan(DragUpdateDetails details) {
    if (_state != GameState.play) return;
    _setPointer(details.localPosition);
  }

  void _setPointer(Offset local) {
    _rawPointer = Offset(
      local.dx.clamp(kTableX + _player.radius + 2, kCX - 10),
      local.dy.clamp(
          kTableY + _player.radius + 2, kTableY + kTableH - _player.radius - 2),
    );
  }
}

// ══════════════════════════════════════
//  PAINTER
// ══════════════════════════════════════

class _GamePainter extends CustomPainter {
  final Puck puck;
  final Mallet player;
  final Mallet cpu;
  final List<Map<String, dynamic>> trail;
  final ParticleSystem particles;
  final GameState state;
  final int tick;
  final double shakeX;
  final double shakeY;
  final int goalFlash;
  final String goalWho;
  final double goalMsgScale;
  final double sloMoAlpha;
  final String speedUpMsg;
  final int speedUpTimer;

  _GamePainter({
    required this.puck,
    required this.player,
    required this.cpu,
    required this.trail,
    required this.particles,
    required this.state,
    required this.tick,
    required this.shakeX,
    required this.shakeY,
    required this.goalFlash,
    required this.goalWho,
    required this.goalMsgScale,
    required this.sloMoAlpha,
    required this.speedUpMsg,
    required this.speedUpTimer,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(shakeX, shakeY);

    _drawTable(canvas, size);
    _drawParticles(canvas);
    _drawPuck(canvas);
    _drawMallet(canvas, cpu, const Color(0xFF2A0A0A), const Color(0xFFFF2D55));
    _drawMallet(
        canvas, player, const Color(0xFF0A1A2A), const Color(0xFF00D4FF));
    _drawGoalFlash(canvas, size);
    _drawSpeedUpMsg(canvas, size);
    _drawSloMoOverlay(canvas, size);

    canvas.restore();
  }

  void _drawTable(Canvas canvas, Size size) {
    // Outer glow
    final glowPaint = Paint()
      ..color = const Color(0xFF00B4FF).withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(kTableX - 4, kTableY - 4, kTableW + 8, kTableH + 8),
        const Radius.circular(14),
      ),
      glowPaint,
    );

    // Surface gradient
    final surfGrad = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: const [Color(0xFF0A1A2E), Color(0xFF071422), Color(0xFF0A1A2E)],
      stops: const [0, 0.5, 1],
    );
    final surfPaint = Paint()
      ..shader = surfGrad.createShader(
        Rect.fromLTWH(kTableX, kTableY, kTableW, kTableH),
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(kTableX, kTableY, kTableW, kTableH),
        const Radius.circular(10),
      ),
      surfPaint,
    );

    // Air holes
    final holePaint = Paint()
      ..color = const Color(0xFF44AAFF).withOpacity(0.055);
    for (double gx = kTableX + 18; gx < kTableX + kTableW - 10; gx += 18) {
      for (double gy = kTableY + 18; gy < kTableY + kTableH - 10; gy += 18) {
        canvas.drawCircle(Offset(gx, gy), 1.8, holePaint);
      }
    }

    // Center circle
    final centerPaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final dashPath = Path();
    // Simplified dashed circle
    const numSegments = 24;
    for (int i = 0; i < numSegments; i += 2) {
      final a1 = (i / numSegments) * 2 * pi;
      final a2 = ((i + 1) / numSegments) * 2 * pi;
      dashPath.addArc(
        Rect.fromCircle(center: Offset(kCX, kCY), radius: 60),
        a1,
        a2 - a1,
      );
    }
    canvas.drawPath(dashPath, centerPaint);

    // Center line
    final linePaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.12)
      ..strokeWidth = 2;
    for (double y = kTableY + 2; y < kTableY + kTableH; y += 16) {
      canvas.drawLine(Offset(kCX, y), Offset(kCX, y + 8), linePaint);
    }

    // Center dot
    final dotPaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(Offset(kCX, kCY), 5, dotPaint);

    // Rails
    final railPaint = Paint()..color = const Color(0xFF1A4A6E);
    canvas.drawRect(Rect.fromLTWH(kTableX, kTableY, kTableW, 8), railPaint);
    canvas.drawRect(
        Rect.fromLTWH(kTableX, kTableY + kTableH - 8, kTableW, 8), railPaint);

    // Rail glow lines
    final railGlowPaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.7)
      ..strokeWidth = 2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawLine(
      Offset(kTableX + 2, kTableY + 2),
      Offset(kTableX + kTableW - 2, kTableY + 2),
      railGlowPaint,
    );
    canvas.drawLine(
      Offset(kTableX + 2, kTableY + kTableH - 2),
      Offset(kTableX + kTableW - 2, kTableY + kTableH - 2),
      railGlowPaint,
    );

    // Goals
    _drawGoal(canvas, true);
    _drawGoal(canvas, false);

    // Goal posts
    for (final gy in [kGoalY1, kGoalY2]) {
      final postPaint = Paint()
        ..color = const Color(0xFF00D4FF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(kTableX, gy), 5, postPaint);

      final postPaint2 = Paint()
        ..color = const Color(0xFFFF2D55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(kTableX + kTableW, gy), 5, postPaint2);
    }
  }

  void _drawGoal(Canvas canvas, bool left) {
    final col = left ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55);
    final x = left ? kTableX : kTableX + kTableW;
    final dir = left ? -1.0 : 1.0;

    final paint = Paint()
      ..color = col.withOpacity(0.7)
      ..strokeWidth = 2.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    canvas.drawLine(
        Offset(x, kGoalY1), Offset(x + dir * kGoalDepth, kGoalY1), paint);
    canvas.drawLine(
        Offset(x, kGoalY2), Offset(x + dir * kGoalDepth, kGoalY2), paint);

    final backPaint = Paint()
      ..color = col.withOpacity(0.3)
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(x + dir * kGoalDepth, kGoalY1),
      Offset(x + dir * kGoalDepth, kGoalY2),
      backPaint,
    );
  }

  void _drawPuck(Canvas canvas) {
    final spd = puck.vel.distance;

    // Trail
    for (int i = 0; i < trail.length; i++) {
      final t = trail[i];
      final prog = i / trail.length;
      final ts = t['spd'] as double;
      final r = prog * 9 * min(ts / 6, 1.0);
      if (r < 0.5) continue;
      final tp = t['pos'] as Offset;
      final trailPaint = Paint()
        ..color = const Color(0xFF00D4FF).withOpacity(
            (prog * 0.55 * min(ts / 5, 1.0)).clamp(0.0, 1.0))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r);
      canvas.drawCircle(tp, r * 2.2, trailPaint);
    }

    // Glow
    final glowPaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.18)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 24 + spd * 1.5);
    canvas.drawCircle(puck.pos, puck.radius + 14, glowPaint);

    // Body
    final bodyGrad = RadialGradient(
      center: const Alignment(-0.3, -0.3),
      colors: const [Colors.white, Color(0xFFCCCCCC)],
    );
    final bodyPaint = Paint()
      ..shader = bodyGrad.createShader(
        Rect.fromCircle(center: puck.pos, radius: puck.radius),
      );
    canvas.drawCircle(puck.pos, puck.radius, bodyPaint);

    // Neon rim
    final rimPaint = Paint()
      ..color = const Color(0xFF00D4FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(puck.pos, puck.radius - 1, rimPaint);

    // Inner ring
    final innerPaint = Paint()
      ..color = const Color(0xFF00D4FF).withOpacity(0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(puck.pos, puck.radius * 0.55, innerPaint);

    // Highlight
    final hlPaint = Paint()..color = Colors.white.withOpacity(0.17);
    canvas.save();
    canvas.translate(
        puck.pos.dx - puck.radius * 0.28, puck.pos.dy - puck.radius * 0.3);
    canvas.rotate(-0.4);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: puck.radius * 0.76,
        height: puck.radius * 0.44,
      ),
      hlPaint,
    );
    canvas.restore();
  }

  void _drawMallet(Canvas canvas, Mallet m, Color base, Color glow) {
    final mr = m.radius;

    // Outer glow halo
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.transparent,
          glow.withOpacity(0.13),
          Colors.transparent,
        ],
        stops: const [0, 0.6, 1],
      ).createShader(
        Rect.fromCircle(center: m.pos, radius: mr + 18),
      );
    canvas.drawCircle(m.pos, mr + 18, haloPaint);

    // Shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(m.pos + const Offset(3, 4), mr * 0.95, shadowPaint);

    // Skirt
    final skirtGrad = RadialGradient(
      center: const Alignment(-0.2, -0.2),
      colors: [
        _lighten(base, 0.12),
        base,
        _darken(base, 0.45),
      ],
      stops: const [0, 0.65, 1],
    );
    final skirtPaint = Paint()
      ..shader = skirtGrad.createShader(
        Rect.fromCircle(center: m.pos, radius: mr),
      );
    canvas.drawCircle(m.pos, mr, skirtPaint);

    // Neon rim
    final rimPaint = Paint()
      ..color = glow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(m.pos, mr - 1.5, rimPaint);

    // Groove
    final grooveR = mr * 0.72;
    final groovePaint = Paint()
      ..color = Colors.black.withOpacity(0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(m.pos, grooveR, groovePaint);

    // Dome
    final domeR = mr * 0.62;
    final domeGrad = RadialGradient(
      center: const Alignment(-0.3, -0.35),
      colors: [
        _lighten(base, 0.35),
        _lighten(base, 0.1),
        _darken(base, 0.2),
      ],
      stops: const [0, 0.5, 1],
    );
    final domePaint = Paint()
      ..shader = domeGrad.createShader(
        Rect.fromCircle(center: m.pos, radius: domeR),
      );
    canvas.drawCircle(m.pos, domeR, domePaint);

    // Center dot
    final dotPaint = Paint()
      ..color = glow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawCircle(m.pos, 4.5, dotPaint);

    // Highlight
    final hlPaint = Paint()..color = Colors.white.withOpacity(0.28);
    canvas.save();
    canvas.translate(m.pos.dx - domeR * 0.3, m.pos.dy - domeR * 0.32);
    canvas.rotate(-0.5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: domeR * 0.64,
        height: domeR * 0.36,
      ),
      hlPaint,
    );
    canvas.restore();
  }

  void _drawParticles(Canvas canvas) {
    for (final p in particles.particles) {
      if (!p.alive) continue;
      final lifeClamped = p.life.clamp(0.0, 1.0);
      final opacity =
          (pow(lifeClamped, 1.4).toDouble() * 0.9).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = p.color.withOpacity(opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(p.pos, p.size * lifeClamped, paint);
    }
  }

  void _drawGoalFlash(Canvas canvas, Size size) {
    if (goalFlash <= 0 || state != GameState.goal) return;
    final prog = (goalFlash / 160).clamp(0.0, 1.0);
    final isP = goalWho == 'p';

    // Flash
    final flashPaint = Paint()
      ..color = (isP ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55))
          .withOpacity((prog * 3).clamp(0.0, 0.16));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), flashPaint);

    // Text
    final scale = 1.0 - pow(1.0 - goalMsgScale.clamp(0.0, 1.0), 3).toDouble();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);

    final tp = TextPainter(
      text: TextSpan(
        text: 'GOAL!',
        style: GoogleFonts.orbitron(
          fontSize: 64,
          fontWeight: FontWeight.w900,
          color: isP ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55),
          shadows: [
            Shadow(
              color: isP ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55),
              blurRadius: 40,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2 - 10));

    final subP = TextPainter(
      text: TextSpan(
        text: isP ? 'YOU SCORE' : 'CPU SCORES',
        style: GoogleFonts.rajdhani(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 6,
          color: (isP ? const Color(0xFF00D4FF) : const Color(0xFFFF2D55))
              .withOpacity(0.75),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    subP.paint(canvas, Offset(-subP.width / 2, 22));

    canvas.restore();
  }

  void _drawSpeedUpMsg(Canvas canvas, Size size) {
    if (speedUpTimer <= 0) return;
    final t = speedUpTimer / 130;
    final scale = t > 0.85 ? 0.5 + (1 - (t - 0.85) / 0.15) * 0.5 : 1.0;
    final alpha = t < 0.2 ? t / 0.2 : 1.0;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 - 60);
    canvas.scale(scale);
    final tp = TextPainter(
      text: TextSpan(
        text: speedUpMsg,
        style: GoogleFonts.orbitron(
          fontSize: 34,
          fontWeight: FontWeight.w900,
          color: const Color(0xFFFFC940),
          shadows: const [
            Shadow(color: Color(0xFFFFC940), blurRadius: 24),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Opacity simulation via stack not needed — shadow visible
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  void _drawSloMoOverlay(Canvas canvas, Size size) {
    if (sloMoAlpha <= 0) return;
    final w = size.width, h = size.height;

    // Vignette
    final vigPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.transparent,
          Colors.black.withOpacity((0.65 * sloMoAlpha).clamp(0.0, 1.0)),
        ],
        stops: const [0.3, 1],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), vigPaint);

    // Letterbox
    final barH = 32 * sloMoAlpha;
    final barPaint = Paint()
      ..color = Colors.black.withOpacity((0.88 * sloMoAlpha).clamp(0.0, 1.0));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, barH), barPaint);
    canvas.drawRect(Rect.fromLTWH(0, h - barH, w, barH), barPaint);

    // GAME POINT text
    if (sloMoAlpha > 0.5) {
      final tp = TextPainter(
        text: TextSpan(
          text: '⚡  GAME POINT  ⚡',
          style: GoogleFonts.orbitron(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: const Color(0xFFFFC940),
            shadows: const [
              Shadow(color: Color(0xFFFFC940), blurRadius: 14),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas, Offset(w / 2 - tp.width / 2, barH * 0.72 - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _GamePainter old) => true;
}

// ── Utils ──
Color _darken(Color c, double amt) {
  return Color.fromARGB(
    c.alpha,
    max(0, (c.red - amt * 255).round()),
    max(0, (c.green - amt * 255).round()),
    max(0, (c.blue - amt * 255).round()),
  );
}

Color _lighten(Color c, double amt) {
  return Color.fromARGB(
    c.alpha,
    min(255, (c.red + amt * 255).round()),
    min(255, (c.green + amt * 255).round()),
    min(255, (c.blue + amt * 255).round()),
  );
}
