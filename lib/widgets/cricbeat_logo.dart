import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/glass_components.dart';

/// CricBeat brand logo inspired by classic cricket-ball seam typography:
/// a stitched cricket-ball emblem paired with a bold CricBeat wordmark.
class CricBeatLogo extends StatelessWidget {
  final double height;
  final bool compact;
  final bool onEmeraldBadge;

  const CricBeatLogo({
    super.key,
    this.height = 28,
    this.compact = false,
    this.onEmeraldBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return CricBeatBallMark(size: height);
    }

    if (onEmeraldBadge) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: height * 0.42, vertical: height * 0.16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF009270), Color(0xFF059669)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF009270).withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CricBeatBallMark(size: height * 0.85, inverted: true),
            SizedBox(width: height * 0.26),
            Transform(
              transform: Matrix4.skewX(-0.14),
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: height * 0.62,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    height: 1.0,
                  ),
                  children: const [
                    TextSpan(text: 'cric', style: TextStyle(color: Colors.white)),
                    TextSpan(text: 'beat', style: TextStyle(color: Color(0xFFD1FAE5))),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CricBeatBallMark(size: height),
          SizedBox(width: height * 0.28),
          Transform(
            transform: Matrix4.skewX(-0.12),
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: height * 0.66,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  height: 1.0,
                ),
                children: const [
                  TextSpan(text: 'Cric', style: TextStyle(color: GlassTokens.inkPrimary)),
                  TextSpan(text: 'Beat', style: TextStyle(color: Color(0xFF009270))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular cricket-ball emblem with stitched seam arc and bold "cb" monogram.
class CricBeatBallMark extends StatelessWidget {
  final double size;
  final bool inverted;

  const CricBeatBallMark({
    super.key,
    this.size = 30,
    this.inverted = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CricBeatBallPainter(inverted: inverted),
        child: Center(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-0.14),
            child: Text(
              'cb',
              style: TextStyle(
                color: inverted ? const Color(0xFF009270) : Colors.white,
                fontSize: size * 0.44,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.8,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CricBeatBallPainter extends CustomPainter {
  final bool inverted;

  _CricBeatBallPainter({required this.inverted});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final bgPaint = Paint()
      ..shader = LinearGradient(
        colors: inverted
            ? [Colors.white, const Color(0xFFECFDF5)]
            : [const Color(0xFF009270), const Color(0xFF059669)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, bgPaint);

    // Subtle stitched cricket-ball seam arc on the top-left perimeter
    final seamPaint = Paint()
      ..color = (inverted ? const Color(0xFF009270) : Colors.white).withValues(alpha: 0.72)
      ..strokeWidth = math.max(1.2, size.width * 0.05)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final seamRect = Rect.fromCircle(
      center: Offset(size.width * 0.68, size.height * 0.68),
      radius: radius * 0.92,
    );

    const dashCount = 6;
    const startAngle = math.pi * 0.98;
    const totalSweep = math.pi * 0.46;
    const step = totalSweep / dashCount;
    for (int i = 0; i < dashCount; i++) {
      final a = startAngle + i * step;
      canvas.drawArc(seamRect, a, step * 0.55, false, seamPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CricBeatBallPainter oldDelegate) =>
      oldDelegate.inverted != inverted;
}
