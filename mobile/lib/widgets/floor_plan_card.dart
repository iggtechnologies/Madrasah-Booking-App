import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../theme/app_theme.dart';

class FloorPlanView extends StatelessWidget {
  final List<RoomModel> rooms;
  final String? selectedRoomId;
  final ValueChanged<RoomModel> onTapRoom;

  const FloorPlanView({
    super.key,
    required this.rooms,
    this.selectedRoomId,
    required this.onTapRoom,
  });

  static const double _aspectRatio = 2577 / 2401;

  bool _pointInPolygon(Offset pt, List<Offset> poly) {
    var inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].dx, yi = poly[i].dy;
      final xj = poly[j].dx, yj = poly[j].dy;
      final intersect = ((yi > pt.dy) != (yj > pt.dy)) &&
          (pt.dx < (xj - xi) * (pt.dy - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  @override
  Widget build(BuildContext context) {
    final mapped = rooms.where((r) => r.map.length >= 3).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.line),
        ),
        child: AspectRatio(
          aspectRatio: _aspectRatio,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              return GestureDetector(
                onTapUp: (details) {
                  final pos = details.localPosition;
                  for (final r in mapped) {
                    final poly = r.map.map((p) => Offset(p.x * w, p.y * h)).toList();
                    if (_pointInPolygon(pos, poly)) {
                      onTapRoom(r);
                      return;
                    }
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset('assets/floor-plan.jpg', fit: BoxFit.fill),
                    CustomPaint(
                      painter: _FloorPlanPainter(
                        rooms: mapped,
                        selectedRoomId: selectedRoomId,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FloorPlanPainter extends CustomPainter {
  final List<RoomModel> rooms;
  final String? selectedRoomId;

  _FloorPlanPainter({required this.rooms, this.selectedRoomId});

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in rooms) {
      final pts = r.map.map((p) => Offset(p.x * size.width, p.y * size.height)).toList();
      if (pts.length < 3) continue;

      final on = selectedRoomId == r.id;
      final dim = selectedRoomId != null && !on;

      final path = Path()..addPolygon(pts, true);

      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = on
            ? AppColors.wood.withValues(alpha: 0.60)
            : AppColors.gold.withValues(alpha: dim ? 0.12 : 0.38);

      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = on ? 3.0 : 2.0
        ..color = on
            ? AppColors.gold
            : AppColors.wood.withValues(alpha: dim ? 0.5 : 1.0);

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);

      double minX = pts.first.dx, maxX = pts.first.dx;
      double minY = pts.first.dy, maxY = pts.first.dy;
      for (final p in pts) {
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }

      // Draw BookMyShow-style greyish seat rectangles inside the room polygon
      _drawBmsSeats(canvas, path, r, minX, maxX, minY, maxY);

      final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);

      final haloStyle = TextStyle(
        fontSize: math.max(9, size.width * 0.022),
        fontWeight: FontWeight.w700,
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeJoin = StrokeJoin.round
          ..color = on ? AppColors.woodDeep : Colors.white,
      );
      final textStyle = TextStyle(
        fontSize: math.max(9, size.width * 0.022),
        fontWeight: FontWeight.w700,
        color: on ? Colors.white : AppColors.brandInk,
      );

      final haloPainter = TextPainter(
        text: TextSpan(text: r.name, style: haloStyle),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxX - minX + 20);

      final tp = TextPainter(
        text: TextSpan(text: r.name, style: textStyle),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxX - minX + 20);

      final isSaulat = r.id == 'saulat-room' || r.name.toLowerCase().contains('saulat');
      final labelY = isSaulat ? minY + (maxY - minY) * 0.03 : center.dy - tp.height / 2;
      final offset = Offset(center.dx - tp.width / 2, labelY);
      haloPainter.paint(canvas, offset);
      tp.paint(canvas, offset);
    }
  }

  void _drawBmsSeats(
    Canvas canvas,
    Path roomPath,
    RoomModel room,
    double minX,
    double maxX,
    double minY,
    double maxY,
  ) {
    final w = maxX - minX;
    final h = maxY - minY;
    if (w < 20 || h < 20) return;

    final seatFill = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFBDBDBD).withValues(alpha: 0.72);
    final seatBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0xFF616161).withValues(alpha: 0.9);

    final isSaulat = room.id == 'saulat-room' || room.name.toLowerCase().contains('saulat');
    if (!isSaulat) return;

    canvas.save();
    canvas.clipPath(roomPath);

    // 11-thaal / seating-square layout inside Saulat Room matching the diagram:
    // Top row: 1, 2, 3 | Middle row: 4, 5, 6, 7 | Bottom row: 8, 9, 10, 11
    const rowCounts = [3, 4, 4];
    const maxCols = 4;
    final padX = w * 0.07;
    final topPad = h * 0.22;
    final bottomPad = h * 0.06;
    final usableW = w - padX * 2;
    final usableH = h - topPad - bottomPad;
    final cellW = usableW / maxCols;
    final cellH = usableH / rowCounts.length;
    final squareSize = math.min(cellW, cellH) * 0.92;
    final circleRadius = squareSize * 0.34;

    final boxBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF8C8C8C).withValues(alpha: 0.55);

    final circleFill = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFD6DBD8).withValues(alpha: 0.92);
    final circleBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF556B61);

    var seatNum = 1;
    for (var rIdx = 0; rIdx < rowCounts.length; rIdx++) {
      final cols = rowCounts[rIdx];
      // Top-to-bottom rows
      final cy = minY + topPad + (rIdx + 0.5) * cellH;
      for (var c = 0; c < cols; c++) {
        final cx = minX + padX + (c + 0.5) * cellW;
        // Outer seating square
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy), width: squareSize, height: squareSize),
          boxBorder,
        );
        // Inner numbered circle
        canvas.drawCircle(Offset(cx, cy), circleRadius, circleFill);
        canvas.drawCircle(Offset(cx, cy), circleRadius, circleBorder);

        final numPainter = TextPainter(
          text: TextSpan(
            text: '$seatNum',
            style: TextStyle(
              fontSize: math.max(6.0, circleRadius * 1.05),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2D27),
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout();
        numPainter.paint(
          canvas,
          Offset(cx - numPainter.width / 2, cy - numPainter.height / 2),
        );
        seatNum++;
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) =>
      oldDelegate.rooms != rooms || oldDelegate.selectedRoomId != selectedRoomId;
}
