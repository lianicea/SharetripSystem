import 'package:flutter/material.dart';

class MapPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 1. Base background (light green terrain)
    final bgPaint = Paint()..color = const Color(0xFFDCE8D8);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // 2. Green patches (parks/grassy areas)
    final patchPaint = Paint()..color = const Color(0xFFCCDCC6);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.8, size.height * 0.2), width: 120, height: 80),
      patchPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width * 0.2, size.height * 0.9), width: 100, height: 60),
      patchPaint,
    );

    // 3. Main roads (makapal na puting kalsada)
    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final roadPath1 = Path();
    roadPath1.moveTo(0, size.height * 0.4);
    roadPath1.lineTo(size.width * 0.35, size.height * 0.4);
    roadPath1.quadraticBezierTo(size.width * 0.5, size.height * 0.4, size.width * 0.55, size.height * 0.6);
    roadPath1.lineTo(size.width * 0.55, size.height * 0.85);
    canvas.drawPath(roadPath1, roadPaint);

    final roadPath2 = Path();
    roadPath2.moveTo(size.width * 0.7, 0);
    roadPath2.lineTo(size.width * 0.7, size.height * 0.5);
    roadPath2.lineTo(size.width, size.height * 0.5);
    canvas.drawPath(roadPath2, roadPaint);

    // 4. Minor roads (thin grey lines)
    final minorRoadPaint = Paint()
      ..color = const Color(0xFFB0C4AA)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final minorPath = Path();
    minorPath.moveTo(0, size.height * 0.8);
    minorPath.lineTo(size.width * 0.3, size.height * 0.8);
    minorPath.lineTo(size.width * 0.45, size.height * 0.95);
    canvas.drawPath(minorPath, minorRoadPaint);

    // 5. Route line (purple)
    final routePaint = Paint()
      ..color = const Color(0xFF5D46F6)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    final routePath = Path();
    routePath.moveTo(size.width * 0.1, size.height * 0.45);
    routePath.lineTo(size.width * 0.4, size.height * 0.45);
    routePath.lineTo(size.width * 0.55, size.height * 0.7);
    routePath.lineTo(size.width * 0.75, size.height * 0.7);
    canvas.drawPath(routePath, routePaint);

    // 6. Start marker
    final startMarkerPaint = Paint()..color = const Color(0xFF5D46F6);
    canvas.drawCircle(Offset(size.width * 0.1, size.height * 0.45), 8, startMarkerPaint);

    // 7. End marker
    final endMarkerPaint = Paint()..color = const Color(0xFF1B8A5A);
    canvas.drawCircle(Offset(size.width * 0.75, size.height * 0.7), 8, endMarkerPaint);

    // 8. White outline sa markers
    final outlinePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawCircle(Offset(size.width * 0.1, size.height * 0.45), 8, outlinePaint);
    canvas.drawCircle(Offset(size.width * 0.75, size.height * 0.7), 8, outlinePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}