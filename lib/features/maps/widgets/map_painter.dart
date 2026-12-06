import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/game_map.dart';
import '../models/map_display_settings.dart';

class MapPainter extends CustomPainter {
  final GameMap map;
  final double cellSize;
  final double scale;
  final List<MapPoint>? tempPath;
  final Color tempPathColor;
  final MapDisplaySettings display;
  final TextScaler textScaler;

  MapPainter({
    required this.map,
    required this.cellSize,
    required this.scale,
    this.tempPath,
    this.tempPathColor = const Color(0xFFFF5722),
    this.display = const MapDisplaySettings(),
    this.textScaler = TextScaler.noScaling,
  });

  Color _parse(String hex) {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Cells
    final cellFill = Paint()..style = PaintingStyle.fill;
    final cellBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.black87;

    for (final cell in map.cells) {
      final rect = Rect.fromLTWH(
        cell.x * cellSize,
        cell.y * cellSize,
        cellSize,
        cellSize,
      );
      cellFill.color = _parse(cell.color);
      canvas.drawRect(rect, cellFill);
      if (cell.protected) {
        canvas.drawRect(rect.deflate(0.75), cellBorder);
      }
    }

    // 2. Grid
    if (display.showGrid && scale > 0.35) {
      final grid = Paint()
        ..color = Colors.grey.withOpacity(0.25)
        ..strokeWidth = 0.5;
      final total = map.size * cellSize;
      for (var i = 0; i <= map.size; i++) {
        final pos = i * cellSize;
        canvas.drawLine(Offset(pos, 0), Offset(pos, total), grid);
        canvas.drawLine(Offset(0, pos), Offset(total, pos), grid);
      }
    }

    // 3. Paths
    if (display.showPaths) {
      final linePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final arrowPaint = Paint()..style = PaintingStyle.fill;

      for (final path in map.paths) {
        if (path.points.length < 2) continue;
        linePaint.color = _parse(path.color);
        final p = Path();
        final first = path.points.first;
        p.moveTo(first.x * cellSize + cellSize / 2,
            first.y * cellSize + cellSize / 2);
        for (var i = 1; i < path.points.length; i++) {
          final pt = path.points[i];
          p.lineTo(pt.x * cellSize + cellSize / 2,
              pt.y * cellSize + cellSize / 2);
        }
        canvas.drawPath(p, linePaint);

        if (path.hasArrow) {
          final last = path.points.last;
          final prev = path.points[path.points.length - 2];
          final dx = last.x - prev.x;
          final dy = last.y - prev.y;
          final angle = math.atan2(dy, dx);
          final lx = last.x * cellSize + cellSize / 2;
          final ly = last.y * cellSize + cellSize / 2;
          final arrowSize = cellSize * 1.2;
          arrowPaint.color = _parse(path.color);
          final arrow = Path()
            ..moveTo(lx, ly)
            ..lineTo(lx - arrowSize * math.cos(angle - math.pi / 6),
                ly - arrowSize * math.sin(angle - math.pi / 6))
            ..lineTo(lx - arrowSize * math.cos(angle + math.pi / 6),
                ly - arrowSize * math.sin(angle + math.pi / 6))
            ..close();
          canvas.drawPath(arrow, arrowPaint);
        }
      }
    }

    // 4. Temp path
    if (tempPath != null && tempPath!.isNotEmpty) {
      final tp = Paint()
        ..color = tempPathColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      if (tempPath!.length >= 2) {
        final p = Path();
        final first = tempPath!.first;
        p.moveTo(first.x * cellSize + cellSize / 2,
            first.y * cellSize + cellSize / 2);
        for (var i = 1; i < tempPath!.length; i++) {
          final pt = tempPath![i];
          p.lineTo(pt.x * cellSize + cellSize / 2,
              pt.y * cellSize + cellSize / 2);
        }
        canvas.drawPath(p, tp);
      }
      for (final pt in tempPath!) {
        canvas.drawCircle(
          Offset(pt.x * cellSize + cellSize / 2,
              pt.y * cellSize + cellSize / 2),
          5,
          Paint()..color = tempPathColor,
        );
      }
    }

    // 5. Cities
    for (final city in map.cities) {
      _paintCity(canvas, city);
    }
  }

  Color _labelColor(MapCity city) {
    if (city.textColor != null) return _parse(city.textColor!);
    return Colors.black;
  }

  Color _markerColor(MapCity city) {
    if (city.color != null) return _parse(city.color!);
    switch (city.type) {
      case 'capital':
        return const Color(0xFFF57C00);
      case 'city':
        return const Color(0xFF1976D2);
      default:
        return const Color(0xFF757575);
    }
  }

  void _paintCity(Canvas canvas, MapCity city) {
    final cx = city.x * cellSize + cellSize * 1.5;
    final cy = city.y * cellSize + cellSize * 1.5;
    final rect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: cellSize * 3,
      height: cellSize * 3,
    );

    final fillColor =
        city.color != null ? _parse(city.color!) : Colors.white;
    final marker = _markerColor(city);
    final labelColor = _labelColor(city);

    Color borderColor;
    double borderWidth;
    switch (city.type) {
      case 'capital':
        borderColor = const Color(0xFFF57C00);
        borderWidth = 3;
        break;
      case 'city':
        borderColor = const Color(0xFF1976D2);
        borderWidth = 2;
        break;
      default:
        borderColor = const Color(0xFF757575);
        borderWidth = 1;
    }

    switch (display.cityStyle) {
      case CityStyle.full:
        canvas.drawRect(rect, Paint()..color = fillColor);
        canvas.drawRect(
          rect.deflate(borderWidth / 2),
          Paint()
            ..color = borderColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = borderWidth,
        );
        if (display.showLabels && scale > 0.55) {
          _drawCenteredLabel(canvas, city, cx, cy, labelColor,
              cellSize * 0.32, maxWidth: cellSize * 3 - 4);
        }
        break;

      case CityStyle.outline:
        canvas.drawRect(
          rect.deflate(borderWidth / 2),
          Paint()
            ..color = borderColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = borderWidth,
        );
        if (display.showLabels && scale > 0.55) {
          _drawCenteredLabel(canvas, city, cx, cy, labelColor,
              cellSize * 0.32, maxWidth: cellSize * 3 - 4);
        }
        break;

      case CityStyle.dot:
        final r = city.type == 'capital'
            ? cellSize * 0.9
            : city.type == 'city'
                ? cellSize * 0.7
                : cellSize * 0.5;
        canvas.drawCircle(
          Offset(cx, cy),
          r,
          Paint()..color = city.color != null ? fillColor : marker,
        );
        if (display.showLabels && scale > 0.6) {
          _drawLabelAdjacent(
            canvas,
            city,
            cx,
            cy + r,
            labelColor,
            cellSize * 0.28,
            below: true,
          );
        }
        break;

    case CityStyle.floating:
      // Квадраты (если включены) или точки
      if (display.floatingKeepSquares) {
        canvas.drawRect(rect, Paint()..color = fillColor);
        canvas.drawRect(
          rect.deflate(borderWidth / 2),
          Paint()
            ..color = borderColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = borderWidth,
        );
      } else {
        final r = city.type == 'capital'
            ? cellSize * 0.8
            : city.type == 'city'
                ? cellSize * 0.6
                : cellSize * 0.45;
        final rScreen = (r * scale).clamp(3.0, 12.0);
        final rActual = rScreen / scale;
        canvas.drawCircle(
          Offset(cx, cy),
          rActual,
          Paint()..color = city.color != null ? fillColor : marker,
        );
      }

      if (display.showLabels) {
        // 1. Координаты внутри квадрата — свой размер
        if (display.floatingKeepSquares && scale > 0.3) {
          final coordMapSize =
              (display.floatingCoordScreenSize / scale).clamp(
            cellSize * 0.18,
            cellSize * 1.2,
          );
          if (coordMapSize * 4 < cellSize * 3.0) {
            _drawCenteredLabel(
              canvas,
              city,
              cx,
              cy,
              labelColor,
              coordMapSize,
              maxWidth: cellSize * 3 - 4,
            );
          }
        }

        // 2. Плавающая подпись снаружи — свой размер
        final labelMapSize =
            (display.floatingFontScreenSize / scale).clamp(
          cellSize * 0.28,
          cellSize * 6.0,
        );
        _drawLabelAdjacent(
          canvas,
          city,
          cx,
          cy,
          labelColor,
          labelMapSize,
          below: !display.labelAbove,
          offset: (display.floatingKeepSquares
                  ? cellSize * 1.6
                  : cellSize * 0.6) +
              labelMapSize * 0.2,
          boldCapital: true,
        );
      }
      break; 
    }
  }

  String _cityLabel(MapCity city) => city.label ?? '${city.x},${city.y}';

  void _drawCenteredLabel(
    Canvas canvas,
    MapCity city,
    double cx,
    double cy,
    Color color,
    double fontSize, {
    required double maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: _cityLabel(city),
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight:
              city.type == 'capital' ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
      textScaler: textScaler, // <-- вот это
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  void _drawLabelAdjacent(
    Canvas canvas,
    MapCity city,
    double cx,
    double cy,
    Color color,
    double fontSize, {
    required bool below,
    double offset = 0,
    bool boldCapital = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: _cityLabel(city),
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: (boldCapital && city.type == 'capital')
              ? FontWeight.w700
              : FontWeight.w500,
          shadows: const [
            Shadow(color: Colors.white70, blurRadius: 2),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
      textScaler: textScaler, // <-- вот это
    )..layout(maxWidth: fontSize * 15);
    final dx = cx - tp.width / 2;
    final dy = below ? cy + offset : cy - tp.height - offset;
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(MapPainter old) {
    return old.map != map ||
        old.cellSize != cellSize ||
        old.tempPath != tempPath ||
        old.display != display ||
        (old.scale - scale).abs() > 0.001;
  }
}