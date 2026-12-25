import 'package:flutter/material.dart';

/// Векторный логотип WhatsApp (зелёное облачко с белой телефонной трубкой).
class WhatsAppIcon extends StatelessWidget {
  final double size;
  final Color color;
  final Color handsetColor;

  const WhatsAppIcon({
    super.key,
    this.size = 20,
    this.color = const Color(0xFF25D366),
    this.handsetColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppIconPainter(
          color: color,
          handsetColor: handsetColor,
        ),
      ),
    );
  }
}

class _WhatsAppIconPainter extends CustomPainter {
  final Color color;
  final Color handsetColor;

  const _WhatsAppIconPainter({
    required this.color,
    required this.handsetColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final bubblePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final bubblePath = Path()
      ..moveTo(12.04, 2.0)
      ..cubicTo(6.52, 2.0, 2.04, 6.48, 2.04, 12.0)
      ..cubicTo(2.04, 13.76, 2.50, 15.48, 3.38, 17.0)
      ..lineTo(2.0, 22.0)
      ..lineTo(7.14, 20.65)
      ..cubicTo(8.62, 21.45, 10.30, 21.92, 12.04, 21.92)
      ..cubicTo(17.56, 21.92, 22.04, 17.44, 22.04, 11.92)
      ..cubicTo(22.04, 6.40, 17.56, 2.0, 12.04, 2.0)
      ..close();

    canvas.drawPath(bubblePath, bubblePaint);

    final handsetPaint = Paint()
      ..color = handsetColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final handsetPath = Path()
      ..moveTo(17.47, 14.38)
      ..cubicTo(17.17, 14.23, 15.70, 13.51, 15.43, 13.41)
      ..cubicTo(15.16, 13.31, 14.96, 13.26, 14.76, 13.56)
      ..cubicTo(14.56, 13.86, 14.00, 14.52, 13.82, 14.72)
      ..cubicTo(13.65, 14.92, 13.48, 14.95, 13.18, 14.80)
      ..cubicTo(12.88, 14.65, 11.92, 14.33, 10.78, 13.32)
      ..cubicTo(9.89, 12.53, 9.29, 11.55, 9.12, 11.25)
      ..cubicTo(8.95, 10.95, 9.10, 10.79, 9.25, 10.64)
      ..cubicTo(9.38, 10.51, 9.55, 10.29, 9.70, 10.12)
      ..cubicTo(9.85, 9.95, 9.90, 9.82, 10.00, 9.62)
      ..cubicTo(10.10, 9.42, 10.05, 9.25, 9.97, 9.10)
      ..cubicTo(9.90, 8.95, 9.30, 7.48, 9.05, 6.88)
      ..cubicTo(8.81, 6.30, 8.56, 6.38, 8.38, 6.37)
      ..cubicTo(8.21, 6.36, 8.01, 6.36, 7.81, 6.36)
      ..cubicTo(7.61, 6.36, 7.29, 6.43, 7.02, 6.73)
      ..cubicTo(6.75, 7.03, 5.98, 7.75, 5.98, 9.21)
      ..cubicTo(5.98, 10.67, 7.05, 12.09, 7.20, 12.29)
      ..cubicTo(7.35, 12.49, 9.30, 15.50, 12.29, 16.79)
      ..cubicTo(13.00, 17.10, 13.56, 17.28, 13.99, 17.42)
      ..cubicTo(14.70, 17.65, 15.35, 17.62, 15.86, 17.54)
      ..cubicTo(16.43, 17.45, 17.62, 16.82, 17.87, 16.12)
      ..cubicTo(18.12, 15.42, 18.12, 14.82, 18.04, 14.70)
      ..cubicTo(17.97, 14.57, 17.77, 14.50, 17.47, 14.38)
      ..close();

    canvas.drawPath(handsetPath, handsetPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WhatsAppIconPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.handsetColor != handsetColor;
  }
}
