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

/// Modern cricket emblem: stadium-emerald badge featuring three cricket stumps
/// with bails and a 3D crimson leather cricket ball with stitched white seam.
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
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          colors: inverted
              ? [Colors.white, const Color(0xFFECFDF5)]
              : [const Color(0xFF064E3B), const Color(0xFF022C22)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: inverted
              ? const Color(0xFF10B981).withValues(alpha: 0.35)
              : const Color(0xFF34D399).withValues(alpha: 0.38),
          width: math.max(1.0, size * 0.035),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF064E3B).withValues(alpha: inverted ? 0.12 : 0.30),
            blurRadius: size * 0.32,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: CustomPaint(
          painter: _CricBeatEmblemPainter(inverted: inverted),
        ),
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

    // 1. Subtle stadium pitch arc at bottom
    final turfPaint = Paint()
      ..color = (inverted ? const Color(0xFF059669) : const Color(0xFF10B981))
          .withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;
    final turfPath = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.5, h * 0.66, w, h * 0.78)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(turfPath, turfPaint);

    // 2. Three Cricket Stumps + Bails (upper-left / center background)
    final stumpColor = inverted ? const Color(0xFF064E3B) : const Color(0xFFF8FAFC);
    final stumpPaint = Paint()
      ..color = stumpColor.withValues(alpha: 0.94)
      ..strokeWidth = math.max(1.3, w * 0.068)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final stumpTopY = h * 0.22;
    final stumpBottomY = h * 0.72;
    final stumpXs = [w * 0.27, w * 0.40, w * 0.53];
    for (final sx in stumpXs) {
      canvas.drawLine(Offset(sx, stumpTopY), Offset(sx, stumpBottomY), stumpPaint);
    }

    // Two bails resting on top of the stumps
    final bailPaint = Paint()
      ..color = const Color(0xFFFBBF24) // Warm gold bails
      ..strokeWidth = math.max(1.2, w * 0.058)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.26, stumpTopY - h * 0.025),
      Offset(w * 0.39, stumpTopY - h * 0.025),
      bailPaint,
    );
    canvas.drawLine(
      Offset(w * 0.41, stumpTopY - h * 0.025),
      Offset(w * 0.54, stumpTopY - h * 0.025),
      bailPaint,
    );

    // 3. 3D Crimson-Red Leather Cricket Ball (foreground lower-right)
    final ballCenter = Offset(w * 0.63, h * 0.62);
    final ballRadius = w * 0.27;

    // Drop shadow behind ball so it separates cleanly from stumps
    canvas.drawCircle(
      ballCenter + Offset(0, h * 0.03),
      ballRadius * 1.05,
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );

    final ballRect = Rect.fromCircle(center: ballCenter, radius: ballRadius);
    final ballPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.35),
        radius: 0.95,
        colors: [
          Color(0xFFF87171), // Glossy leather highlight
          Color(0xFFDC2626), // Classic cherry-red leather
          Color(0xFF7F1D1D), // Deep shadow edge
        ],
        stops: [0.0, 0.48, 1.0],
      ).createShader(ballRect);
    canvas.drawCircle(ballCenter, ballRadius, ballPaint);

    // Subtle specular shine dot
    canvas.drawCircle(
      ballCenter + Offset(-ballRadius * 0.36, -ballRadius * 0.36),
      ballRadius * 0.16,
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // 4. Crisp White Stitched Cricket Seam (clipped inside the ball)
    canvas.save();
    canvas.clipPath(Path()..addOval(ballRect));

    canvas.translate(ballCenter.dx, ballCenter.dy);
    canvas.rotate(-math.pi / 4.2);

    // Center seam ridge
    final seamLinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.88)
      ..strokeWidth = math.max(0.9, ballRadius * 0.10)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Parallel stitch marks along the seam
    final stitchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..strokeWidth = math.max(0.8, ballRadius * 0.095)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final offset = ballRadius * 0.14;
    for (int i = -3; i <= 3; i++) {
      final x = i * (ballRadius * 0.26);
      canvas.drawLine(Offset(x - ballRadius * 0.07, -offset), Offset(x + ballRadius * 0.07, -offset), stitchPaint);
      canvas.drawLine(Offset(x - ballRadius * 0.07, offset), Offset(x + ballRadius * 0.07, offset), stitchPaint);
    }
    canvas.drawLine(Offset(-ballRadius, 0), Offset(ballRadius, 0), seamLinePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CricBeatEmblemPainter oldDelegate) =>
      oldDelegate.inverted != inverted;
}
