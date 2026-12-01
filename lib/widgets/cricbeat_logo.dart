import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/glass_components.dart';

/// CricBeat brand logo: a stitched cricket-ball & live-beat pulse mark
/// paired with a sharp, high-contrast CricBeat wordmark.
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
        padding: EdgeInsets.symmetric(horizontal: height * 0.36, vertical: height * 0.14),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.16),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CricBeatBallMark(size: height * 0.85),
            SizedBox(width: height * 0.28),
            RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: height * 0.62,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  height: 1.0,
                ),
                children: const [
                  TextSpan(text: 'Cric', style: TextStyle(color: Colors.white)),
                  TextSpan(text: 'Beat', style: TextStyle(color: Color(0xFF34D399))),
                ],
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
          SizedBox(width: height * 0.3),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: height * 0.68,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
                height: 1.0,
              ),
              children: const [
                TextSpan(text: 'Cric', style: TextStyle(color: GlassTokens.inkPrimary)),
                TextSpan(text: 'Beat', style: TextStyle(color: Color(0xFF009270))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Modern squircle cricket-ball emblem with stitched seam arc and live-beat pulse.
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          colors: inverted
              ? [Colors.white, const Color(0xFFECFDF5)]
              : [const Color(0xFF008766), const Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF009270).withValues(alpha: inverted ? 0.12 : 0.28),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _CricBeatEmblemPainter(inverted: inverted),
      ),
    );
  }
}

class _CricBeatEmblemPainter extends CustomPainter {
  final bool inverted;

  _CricBeatEmblemPainter({required this.inverted});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fg = inverted ? const Color(0xFF008766) : Colors.white;

    // 1. Subtle cricket-ball seam arc in top-left corner
    final seamPaint = Paint()
      ..color = fg.withValues(alpha: 0.38)
      ..strokeWidth = math.max(1.1, w * 0.045)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final seamRect = Rect.fromCircle(
      center: Offset(w * 0.78, h * 0.78),
      radius: w * 0.68,
    );
    for (int i = 0; i < 4; i++) {
      final a = math.pi * 1.06 + i * 0.14;
      canvas.drawArc(seamRect, a, 0.08, false, seamPaint);
    }

    // 2. Crisp "Beat" pulse waveform across the center
    final pulsePaint = Paint()
      ..color = fg
      ..strokeWidth = math.max(1.7, w * 0.085)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.16, h * 0.54)
      ..lineTo(w * 0.33, h * 0.54)
      ..lineTo(w * 0.43, h * 0.28)
      ..lineTo(w * 0.55, h * 0.74)
      ..lineTo(w * 0.66, h * 0.44)
      ..lineTo(w * 0.73, h * 0.54)
      ..lineTo(w * 0.85, h * 0.54);

    canvas.drawPath(path, pulsePaint);
  }

  @override
  bool shouldRepaint(covariant _CricBeatEmblemPainter oldDelegate) =>
      oldDelegate.inverted != inverted;
}
