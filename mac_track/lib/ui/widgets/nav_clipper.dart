import 'package:flutter/material.dart';

class NavClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double fabRadius;
  final double notchMargin;

  NavClipper({
    required this.borderRadius,
    required this.fabRadius,
    required this.notchMargin,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    final double w = size.width;
    final double h = size.height;
    final double r = borderRadius;
    final double cx = w / 2;

    // Smooth Bezier cradle width & depth around the circular popped-up FAB
    final double cradleHalfWidth = fabRadius + notchMargin + 14;
    final double cradleDepth = fabRadius + notchMargin - 2;

    path.moveTo(r, 0);
    path.lineTo(cx - cradleHalfWidth, 0);

    // Smooth S-curve down into cradle center
    path.cubicTo(
      cx - cradleHalfWidth * 0.62,
      0,
      cx - cradleHalfWidth * 0.56,
      cradleDepth,
      cx,
      cradleDepth,
    );

    // Smooth S-curve back up out of cradle center
    path.cubicTo(
      cx + cradleHalfWidth * 0.56,
      cradleDepth,
      cx + cradleHalfWidth * 0.62,
      0,
      cx + cradleHalfWidth,
      0,
    );

    path.lineTo(w - r, 0);
    path.arcToPoint(Offset(w, r), radius: Radius.circular(r));
    path.lineTo(w, h - r);
    path.arcToPoint(Offset(w - r, h), radius: Radius.circular(r));
    path.lineTo(r, h);
    path.arcToPoint(Offset(0, h - r), radius: Radius.circular(r));
    path.lineTo(0, r);
    path.arcToPoint(Offset(r, 0), radius: Radius.circular(r));
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant NavClipper oldClipper) =>
      oldClipper.borderRadius != borderRadius ||
      oldClipper.fabRadius != fabRadius ||
      oldClipper.notchMargin != notchMargin;
}

class NavBorderPainter extends CustomPainter {
  final NavClipper clipper;
  final Color borderColor;
  final double strokeWidth;

  const NavBorderPainter({
    required this.clipper,
    required this.borderColor,
    this.strokeWidth = 0.7,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);
    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant NavBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
