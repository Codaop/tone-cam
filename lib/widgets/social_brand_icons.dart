import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/services/social_share_service.dart';

class SocialBrandIcon extends StatelessWidget {
  const SocialBrandIcon({
    super.key,
    required this.platform,
    this.size = 17.0,
    this.color = Colors.white,
  });

  final SocialPlatform platform;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SocialBrandPainter(
          platform: platform,
          color: color,
        ),
      ),
    );
  }
}

class _SocialBrandPainter extends CustomPainter {
  const _SocialBrandPainter({
    required this.platform,
    required this.color,
  });

  final SocialPlatform platform;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.11).clamp(1.3, 2.6)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (platform) {
      case SocialPlatform.instagram:
        final inset = s * 0.12;
        final rect = Rect.fromLTWH(inset, inset, s - inset * 2, s - inset * 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(s * 0.25)),
          strokePaint,
        );
        canvas.drawCircle(
          Offset(s * 0.5, s * 0.5),
          s * 0.185,
          strokePaint,
        );
        canvas.drawCircle(
          Offset(s * 0.72, s * 0.28),
          (s * 0.058).clamp(0.8, 1.5),
          Paint()..color = color,
        );

      case SocialPlatform.threads:
        // Lingkar luar terbuka + lengkung huruf '@' khas Threads.
        canvas.drawArc(
          Rect.fromCircle(center: Offset(s * 0.50, s * 0.50), radius: s * 0.37),
          -0.38,
          -5.22,
          false,
          strokePaint,
        );
        final innerPath = Path()
          ..moveTo(s * 0.38, s * 0.42)
          ..quadraticBezierTo(s * 0.52, s * 0.32, s * 0.62, s * 0.43)
          ..quadraticBezierTo(s * 0.68, s * 0.53, s * 0.60, s * 0.64)
          ..quadraticBezierTo(s * 0.49, s * 0.73, s * 0.39, s * 0.64)
          ..quadraticBezierTo(s * 0.32, s * 0.55, s * 0.42, s * 0.50)
          ..quadraticBezierTo(s * 0.56, s * 0.46, s * 0.65, s * 0.58)
          ..quadraticBezierTo(s * 0.72, s * 0.67, s * 0.79, s * 0.58);
        canvas.drawPath(innerPath, strokePaint);

      case SocialPlatform.tiktok:
        final notePath = Path()
          ..arcTo(
            Rect.fromCircle(
              center: Offset(s * 0.39, s * 0.68),
              radius: s * 0.17,
            ),
            -math.pi * 0.62,
            -math.pi * 1.38,
            false,
          )
          ..lineTo(s * 0.56, s * 0.17)
          ..quadraticBezierTo(
            s * 0.61,
            s * 0.36,
            s * 0.82,
            s * 0.38,
          );
        canvas.drawPath(notePath, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SocialBrandPainter oldDelegate) {
    return oldDelegate.platform != platform || oldDelegate.color != color;
  }
}
