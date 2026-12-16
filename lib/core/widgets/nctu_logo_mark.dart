import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// NCTU-inspired geometric brand mark matching the SVG in 01_authentication.
class NctuLogoMark extends StatelessWidget {
  final double size;

  const NctuLogoMark({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NctuLogoMarkPainter(),
        isComplex: false,
      ),
    );
  }
}

class _NctuLogoMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / 36.0;
    final double scaleY = size.height / 36.0;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    final RRect frame = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.75, 0.75, 34.5, 34.5),
      const Radius.circular(10),
    );

    final Paint bgPaint = Paint()
      ..color = AppColors.surface
      ..style = PaintingStyle.fill;
    canvas.drawRRect(frame, bgPaint);

    final Paint borderPaint = Paint()
      ..color = AppColors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(frame, borderPaint);

    final Path mPath = Path()
      ..moveTo(10, 25)
      ..lineTo(10, 11)
      ..lineTo(18, 19)
      ..lineTo(26, 11)
      ..lineTo(26, 25);

    final Paint mPaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(mPath, mPaint);

    final Paint dotPaint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(18, 11), 2, dotPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
