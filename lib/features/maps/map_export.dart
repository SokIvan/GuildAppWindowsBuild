import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'models/game_map.dart';
import 'models/map_display_settings.dart';
import 'widgets/map_painter.dart';

Future<bool> exportMapAsPng({
  required GameMap map,
  required MapDisplaySettings display,
  double cellSize = 10.0,
}) async {
  try {
    final nativeSize = Size(
      map.size * cellSize,
      map.size * cellSize,
    );
    // Рендерим в 2 раза больше — картинка будет чётче
    const exportScale = 2.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, nativeSize.width, nativeSize.height),
      Paint()..color = Colors.white,
    );
    canvas.scale(exportScale);
    MapPainter(
      map: map,
      cellSize: cellSize,
      scale: 1.0,
      display: display,
    ).paint(canvas, nativeSize);

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (nativeSize.width * exportScale).toInt(),
      (nativeSize.height * exportScale).toInt(),
    );
    final byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return false;

    final bytes = byteData.buffer.asUint8List();
    await FileSaver.instance.saveFile(
      name: 'map_${map.id}_${DateTime.now().millisecondsSinceEpoch}',
      bytes: bytes,
      ext: 'png',
      mimeType: MimeType.png,
    );
    return true;
  } catch (e) {
    debugPrint('Export map error: $e');
    return false;
  }
}