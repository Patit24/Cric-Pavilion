import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cricbeat_logo.dart';

/// Broadcast-style video-like opening animation for CricBeat.
/// Plays a finite ~2.35s sequence (stadium floodlights -> spinning cricket ball
/// delivery -> impact shockwave -> CricBeat emblem & wordmark reveal -> smooth fade)
/// and unmounts automatically (or immediately when tapped/skipped).
class CricBeatOpeningOverlay extends StatefulWidget {
  const CricBeatOpeningOverlay({super.key});

  @override
  State<CricBeatOpeningOverlay> createState() => _CricBeatOpeningOverlayState();
}

class _CricBeatOpeningOverlayState extends State<CricBeatOpeningOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_dismissed) {
        setState(() => _dismissed = true);
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _skip() {
    if (_dismissed) return;
    _controller.stop();
    setState(() => _dismissed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;

        // Overall fade-out during the final 14% (0.86 -> 1.00), holding the reveal cleanly from 0.56 -> 0.86
        final exitT = ((t - 0.86) / 0.14).clamp(0.0, 1.0);
        final overlayOpacity = 1.0 - Curves.easeInCubic.transform(exitT);
        final exitScale = 1.0 + 0.045 * Curves.easeOut.transform(exitT);

        // Emblem reveal (0.30 -> 0.50)
        final emblemT = ((t - 0.30) / 0.20).clamp(0.0, 1.0);
        final emblemScale = Curves.easeOutBack.transform(emblemT);
        final emblemOpacity = ((t - 0.28) / 0.12).clamp(0.0, 1.0);

        // Wordmark reveal (0.38 -> 0.54) & Tagline reveal (0.45 -> 0.58)
        final wordT = Curves.easeOutCubic.transform(((t - 0.38) / 0.16).clamp(0.0, 1.0));
        final taglineT = Curves.easeOut.transform(((t - 0.45) / 0.13).clamp(0.0, 1.0));

        return IgnorePointer(
          ignoring: exitT > 0.4,
          child: Opacity(
            opacity: overlayOpacity,
            child: Transform.scale(
              scale: exitScale,
              child: GestureDetector(
                onTap: _skip,
                behavior: HitTestBehavior.opaque,
                child: Material(
                  color: Colors.transparent,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Stadium backdrop + floodlights + flying cricket ball + shockwave
                      CustomPaint(
                        painter: _StadiumIntroPainter(progress: t),
                      ),

                      // Center CricBeat Emblem + Wordmark
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Opacity(
                              opacity: emblemOpacity,
                              child: Transform.scale(
                                scale: 0.45 + 0.55 * emblemScale,
                                child: const CricBeatBallMark(size: 108),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Opacity(
                              opacity: wordT,
                              child: Transform.translate(
                                offset: Offset(0, 18 * (1.0 - wordT)),
                                child: RichText(
                                  text: const TextSpan(
                                    style: TextStyle(
                                      fontSize: 40,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1.1,
                                      height: 1.0,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: 'Cric',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      TextSpan(
                                        text: 'Beat',
                                        style: TextStyle(color: Color(0xFF34D399)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: taglineT,
                              child: Transform.translate(
                                offset: Offset(0, 10 * (1.0 - taglineT)),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFF34D399).withValues(alpha: 0.30),
                                    ),
                                  ),
                                  child: const Text(
                                    'LIVE SCORING  •  TOURNAMENTS  •  AUCTIONS',
                                    style: TextStyle(
                                      color: Color(0xFFA7F3D0),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Subtle Skip pill
                      Positioned(
                        right: 20,
                        bottom: 24,
                        child: SafeArea(
                          child: Opacity(
                            opacity: (t * 3).clamp(0.0, 0.78),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                              ),
                              child: const Text(
                                'Skip ›',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StadiumIntroPainter extends CustomPainter {
  final double progress;

  _StadiumIntroPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.44);

    // 1. Deep night-stadium emerald gradient backdrop
    final bgRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.15),
        radius: 1.15,
        colors: [
          Color(0xFF063B2C),
          Color(0xFF031F17),
          Color(0xFF020B08),
        ],
      ).createShader(bgRect);
    canvas.drawRect(bgRect, bgPaint);

    // 2. Sweeping Stadium Floodlight Beams (0.0 -> 0.8)
    final beamAlpha = (math.sin(progress * math.pi) * 0.16).clamp(0.0, 0.16);
    if (beamAlpha > 0.005) {
      final sweep = Curves.easeInOut.transform((progress * 1.4).clamp(0.0, 1.0));
      final leftBeam = Path()
        ..moveTo(-w * 0.05, -h * 0.05)
        ..lineTo(w * (0.20 + 0.38 * sweep), h * 0.95)
        ..lineTo(w * (0.42 + 0.38 * sweep), h * 0.95)
        ..close();
      canvas.drawPath(
        leftBeam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF34D399).withValues(alpha: beamAlpha * 1.4),
              const Color(0xFF10B981).withValues(alpha: 0.0),
            ],
          ).createShader(bgRect),
      );

      final rightBeam = Path()
        ..moveTo(w * 1.05, -h * 0.05)
        ..lineTo(w * (0.80 - 0.38 * sweep), h * 0.95)
        ..lineTo(w * (0.58 - 0.38 * sweep), h * 0.95)
        ..close();
      canvas.drawPath(
        rightBeam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFBBF24).withValues(alpha: beamAlpha * 0.9),
              const Color(0xFF10B981).withValues(alpha: 0.0),
            ],
          ).createShader(bgRect),
      );
    }

    // 3. Subtle stadium pitch crease lines drawing in (0.05 -> 0.55)
    final creaseT = Curves.easeOutCubic.transform(((progress - 0.05) / 0.45).clamp(0.0, 1.0));
    if (creaseT > 0) {
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.07 * creaseT)
        ..strokeWidth = 1.2;
      final halfSpan = (w * 0.36) * creaseT;
      canvas.drawLine(
        Offset(center.dx - halfSpan, center.dy + 78),
        Offset(center.dx + halfSpan, center.dy + 78),
        linePaint,
      );
      canvas.drawCircle(
        center,
        math.min(w, h) * 0.28 * creaseT,
        Paint()
          ..color = const Color(0xFF34D399).withValues(alpha: 0.08 * creaseT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // 4. Flying Spinning Cricket Ball Delivery (0.05 -> 0.34)
    if (progress >= 0.04 && progress <= 0.36) {
      final flyT = Curves.easeInOutCubic.transform(((progress - 0.04) / 0.30).clamp(0.0, 1.0));
      final start = Offset(w * 0.88, h * 0.14);
      final control = Offset(w * 0.62, h * 0.62);
      final pos = _quadBezier(start, control, center, flyT);

      // Speed trail arc
      final trailPaint = Paint()
        ..color = const Color(0xFFEF4444).withValues(alpha: 0.35 * (1.0 - flyT * 0.5))
        ..strokeWidth = 4.0 + 6.0 * flyT
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final prevPos = _quadBezier(start, control, center, math.max(0.0, flyT - 0.14));
      canvas.drawLine(prevPos, pos, trailPaint);

      // Spinning 3D red cricket ball
      final ballRadius = 10.0 + 28.0 * flyT;
      final rect = Rect.fromCircle(center: pos, radius: ballRadius);
      canvas.drawCircle(
        pos,
        ballRadius,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.35),
            colors: [Color(0xFFF87171), Color(0xFFDC2626), Color(0xFF7F1D1D)],
            stops: [0.0, 0.5, 1.0],
          ).createShader(rect),
      );

      // Rotating seam on flying ball
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(flyT * math.pi * 3.5);
      final seamPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..strokeWidth = math.max(1.2, ballRadius * 0.1)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(-ballRadius, 0), Offset(ballRadius, 0), seamPaint);
      canvas.restore();
    }

    // 5. Impact Shockwave Rings when ball lands in emblem (0.30 -> 0.65)
    if (progress >= 0.30) {
      final waveT = Curves.easeOutCubic.transform(((progress - 0.30) / 0.35).clamp(0.0, 1.0));
      final waveAlpha = (1.0 - waveT).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        38 + math.min(w, h) * 0.36 * waveT,
        Paint()
          ..color = const Color(0xFF34D399).withValues(alpha: 0.45 * waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 * (1.0 - waveT * 0.6),
      );
      canvas.drawCircle(
        center,
        24 + math.min(w, h) * 0.24 * waveT,
        Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: 0.35 * waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  Offset _quadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final mt = 1.0 - t;
    return Offset(
      mt * mt * p0.dx + 2 * mt * t * p1.dx + t * t * p2.dx,
      mt * mt * p0.dy + 2 * mt * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _StadiumIntroPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
