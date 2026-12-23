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

      final offset = Offset(center.dx - tp.width / 2, center.dy - tp.height / 2);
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

    canvas.save();
    canvas.clipPath(roomPath);

    final isSaulat = room.id == 'saulat-room' || room.name.toLowerCase().contains('saulat');
    if (isSaulat) {
      // Exact 21-seat 50"x50" BMS layout inside Tilawat/Saulat Room:
      // 4 rows from bottom to top: 6, 6, 5, 4 seats
      const rowCounts = [6, 6, 5, 4];
      const maxCols = 6;
      final padX = w * 0.08;
      final padY = h * 0.10;
      final usableW = w - padX * 2;
      final usableH = h - padY * 2;
      final cellW = usableW / maxCols;
      final cellH = usableH / rowCounts.length;
      final seatSize = math.min(cellW, cellH) * 0.72;

      for (var rIdx = 0; rIdx < rowCounts.length; rIdx++) {
        final cols = rowCounts[rIdx];
        // rIdx 0 = bottom row, rIdx 3 = top row
        final y = maxY - padY - (rIdx + 0.5) * cellH - seatSize / 2;
        for (var c = 0; c < cols; c++) {
          final x = minX + padX + c * cellW + (cellW - seatSize) / 2;
          final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, seatSize, seatSize),
            const Radius.circular(2),
          );
          canvas.drawRRect(rrect, seatFill);
          canvas.drawRRect(rrect, seatBorder);
        }
      }
    } else if (room.capacity > 0) {
      final count = math.min(room.capacity, 25);
      final cols = math.min(5, math.max(2, math.sqrt(count).ceil()));
      final rows = (count / cols).ceil();
      final padX = w * 0.10;
      final padY = h * 0.12;
      final cellW = (w - padX * 2) / cols;
      final cellH = (h - padY * 2) / rows;
      final seatSize = math.min(cellW, cellH) * 0.68;

      var drawn = 0;
      for (var rIdx = 0; rIdx < rows && drawn < count; rIdx++) {
        final y = minY + padY + rIdx * cellH + (cellH - seatSize) / 2;
        for (var c = 0; c < cols && drawn < count; c++) {
          final x = minX + padX + c * cellW + (cellW - seatSize) / 2;
          final rrect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, seatSize, seatSize),
            const Radius.circular(1.5),
          );
          canvas.drawRRect(rrect, seatFill);
          canvas.drawRRect(rrect, seatBorder);
          drawn++;
        }
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FloorPlanPainter oldDelegate) =>
      oldDelegate.rooms != rooms || oldDelegate.selectedRoomId != selectedRoomId;
}
