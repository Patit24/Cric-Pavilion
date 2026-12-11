import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cricbeat_logo.dart';

/// Broadcast-style 60fps opening animation for CricBeat.
/// Uses GPU-composited transitions, RepaintBoundary isolation, and zero per-frame
/// Shader/clipPath allocations so it stays smooth even on mobile web.
class CricBeatOpeningOverlay extends StatefulWidget {
  const CricBeatOpeningOverlay({super.key});

  @override
  State<CricBeatOpeningOverlay> createState() => _CricBeatOpeningOverlayState();
}

class _CricBeatOpeningOverlayState extends State<CricBeatOpeningOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _emblemScale;
  late final Animation<double> _emblemOpacity;
  late final Animation<double> _wordOpacity;
  late final Animation<Offset> _wordSlide;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _exitOpacity;
  late final Animation<double> _exitScale;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    _emblemScale = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.48, curve: Curves.easeOutBack),
      ),
    );
    _emblemOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.26, 0.38, curve: Curves.easeOut),
    );
    _wordOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.36, 0.52, curve: Curves.easeOutCubic),
    );
    _wordSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.36, 0.52, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.44, 0.58, curve: Curves.easeOut),
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.85, 1.0, curve: Curves.easeInCubic),
      ),
    );
    _exitScale = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.85, 1.0, curve: Curves.easeOut),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted && !_dismissed) {
        setState(() => _dismissed = true);
      }
    });

    // Start after the first frame settles so initial route layout doesn't drop intro frames.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dismissed) {
        _controller.forward();
      }
    });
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

    return RepaintBoundary(
      child: ScaleTransition(
        scale: _exitScale,
        child: FadeTransition(
          opacity: _exitOpacity,
          child: GestureDetector(
            onTap: _skip,
            behavior: HitTestBehavior.opaque,
            child: Material(
              color: Colors.transparent,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Static stadium backdrop (painted once, never re-allocated per frame)
                  const RepaintBoundary(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, -0.15),
                          radius: 1.15,
                          colors: [
                            Color(0xFF063B2C),
                            Color(0xFF031F17),
                            Color(0xFF020B08),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 2. Lightweight 60fps canvas layer (only animates during 0.0 -> 0.65)
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _StadiumIntroPainter(progress: _controller.value),
                        );
                      },
                    ),
                  ),

                  // 3. GPU-composited Emblem + Wordmark + Tagline (zero widget rebuilds per frame)
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FadeTransition(
                          opacity: _emblemOpacity,
                          child: ScaleTransition(
                            scale: _emblemScale,
                            child: const RepaintBoundary(
                              child: CricBeatBallMark(size: 108),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        FadeTransition(
                          opacity: _wordOpacity,
                          child: SlideTransition(
                            position: _wordSlide,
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
                        FadeTransition(
                          opacity: _taglineOpacity,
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
                      ],
                    ),
                  ),

                  // 4. Subtle Skip pill
                  Positioned(
                    right: 20,
                    bottom: 24,
                    child: SafeArea(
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
                ],
              ),
            ),
          ),
        ),
      ),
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

    // 1. Sweeping Stadium Floodlight Beams (solid translucent fills, zero Shader allocs)
    if (progress < 0.72) {
      final beamAlpha = (math.sin((progress / 0.72) * math.pi) * 0.09).clamp(0.0, 0.09);
      if (beamAlpha > 0.005) {
        final sweep = Curves.easeInOut.transform((progress * 1.5).clamp(0.0, 1.0));
        final leftBeam = Path()
          ..moveTo(-w * 0.05, -h * 0.05)
          ..lineTo(w * (0.20 + 0.36 * sweep), h * 0.95)
          ..lineTo(w * (0.42 + 0.36 * sweep), h * 0.95)
          ..close();
        canvas.drawPath(
          leftBeam,
          Paint()..color = const Color(0xFF34D399).withValues(alpha: beamAlpha),
        );

        final rightBeam = Path()
          ..moveTo(w * 1.05, -h * 0.05)
          ..lineTo(w * (0.80 - 0.36 * sweep), h * 0.95)
          ..lineTo(w * (0.58 - 0.36 * sweep), h * 0.95)
          ..close();
        canvas.drawPath(
          rightBeam,
          Paint()..color = const Color(0xFFFBBF24).withValues(alpha: beamAlpha * 0.7),
        );
      }
    }

    // 2. Subtle pitch crease & stadium ring
    final creaseT = Curves.easeOutCubic.transform(((progress - 0.03) / 0.32).clamp(0.0, 1.0));
    if (creaseT > 0) {
      final halfSpan = (w * 0.34) * creaseT;
      canvas.drawLine(
        Offset(center.dx - halfSpan, center.dy + 78),
        Offset(center.dx + halfSpan, center.dy + 78),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.07 * creaseT)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        center,
        math.min(w, h) * 0.27 * creaseT,
        Paint()
          ..color = const Color(0xFF34D399).withValues(alpha: 0.08 * creaseT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // 3. Flying Spinning Cricket Ball Delivery (0.04 -> 0.32)
    if (progress >= 0.04 && progress <= 0.33) {
      final flyT = Curves.easeInOutCubic.transform(((progress - 0.04) / 0.28).clamp(0.0, 1.0));
      final start = Offset(w * 0.88, h * 0.14);
      final control = Offset(w * 0.62, h * 0.62);
      final pos = _quadBezier(start, control, center, flyT);
      final prevPos = _quadBezier(start, control, center, math.max(0.0, flyT - 0.14));

      // Speed trail arc
      canvas.drawLine(
        prevPos,
        pos,
        Paint()
          ..color = const Color(0xFFEF4444).withValues(alpha: 0.34 * (1.0 - flyT * 0.5))
          ..strokeWidth = 4.0 + 6.0 * flyT
          ..strokeCap = StrokeCap.round,
      );

      // 3D crimson cricket ball (layered circles — zero Shader/clipPath per frame)
      final ballRadius = 10.0 + 26.0 * flyT;
      canvas.drawCircle(pos, ballRadius, Paint()..color = const Color(0xFF991B1B));
      canvas.drawCircle(
        pos + Offset(-ballRadius * 0.12, -ballRadius * 0.12),
        ballRadius * 0.84,
        Paint()..color = const Color(0xFFDC2626),
      );
      canvas.drawCircle(
        pos + Offset(-ballRadius * 0.34, -ballRadius * 0.34),
        ballRadius * 0.22,
        Paint()..color = const Color(0xFFFCA5A5).withValues(alpha: 0.65),
      );

      // Rotating seam chord inside ball bounds
      final angle = flyT * math.pi * 3.5;
      final dx = math.cos(angle) * ballRadius * 0.82;
      final dy = math.sin(angle) * ballRadius * 0.82;
      canvas.drawLine(
        pos - Offset(dx, dy),
        pos + Offset(dx, dy),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.92)
          ..strokeWidth = math.max(1.2, ballRadius * 0.1)
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Impact Shockwave Rings (0.28 -> 0.62)
    if (progress >= 0.28 && progress <= 0.64) {
      final waveT = Curves.easeOutCubic.transform(((progress - 0.28) / 0.34).clamp(0.0, 1.0));
      final waveAlpha = (1.0 - waveT).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        38 + math.min(w, h) * 0.35 * waveT,
        Paint()
          ..color = const Color(0xFF34D399).withValues(alpha: 0.42 * waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * (1.0 - waveT * 0.6),
      );
      canvas.drawCircle(
        center,
        24 + math.min(w, h) * 0.23 * waveT,
        Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: 0.32 * waveAlpha)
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
  bool shouldRepaint(covariant _StadiumIntroPainter oldDelegate) {
    // Stop repainting the canvas during the static hold & fade-out (progress > 0.65)
    if (oldDelegate.progress > 0.65 && progress > 0.65) return false;
    return oldDelegate.progress != progress;
  }
}
