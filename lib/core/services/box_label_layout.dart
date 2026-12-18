import '../constants/listener_constants.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:barcode/barcode.dart';
import 'package:flutter/painting.dart';

/// Split Box layout in the same 148 × 105 mm coordinate system as Odoo.
class BoxLabelLayout {
  BoxLabelLayout.fromData(Object? data, {this.isMerge = false})
    : labels = _parse(data);

  final bool isMerge;
  final List<Map<String, String>> labels;

  static List<Map<String, String>> _parse(Object? data) {
    if (data is! List || data.length != 2) {
      throw const FormatException('Label asal dan tujuan wajib tersedia.');
    }
    return data.map((entry) {
      if (entry is! Map) throw const FormatException('Data label tidak valid.');
      final fields = <String, String>{};
      for (final key in [
        'box',
        'assy',
        'quantity',
        'payload',
        'assy_name',
        'ref_pno',
      ]) {
        final value = entry[key];
        if (value is! String ||
            value.length > 1024 ||
            (['box', 'assy', 'quantity', 'payload'].contains(key) &&
                value.trim().isEmpty)) {
          throw FormatException('Data label tidak valid ($key).');
        }
        fields[key] = value;
      }
      return fields;
    }).toList();
  }

  Future<ui.Image> renderPage(
    int width,
    int height,
    int page, {
    required bool sticker,
    EdgeInsets margins = EdgeInsets.zero,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
    final slots = sticker ? 1 : 2;
    final contentWidth = width - margins.horizontal;
    final slotHeight = (height - margins.vertical) / slots;
    if (contentWidth <= 0 || slotHeight <= 0) {
      throw const FormatException('Margin melebihi ukuran kertas.');
    }
    canvas.translate(margins.left, margins.top);
    final scale = math.min(contentWidth / 148, slotHeight / 105);
    for (var i = 0; i < slots; i++) {
      canvas.save();
      canvas.translate(
        (contentWidth - 148 * scale) / 2,
        i * slotHeight + (slotHeight - 105 * scale) / 2,
      );
      canvas.scale(scale);
      _draw(canvas, sticker ? page : i);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  void _draw(ui.Canvas canvas, int index) {
    final label = labels[index];
    // Keep the source slot white without shifting the destination label.
    if (index == 0 && double.tryParse(label['quantity']!) == 0) return;

    final line = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 0.25;
    void cell(
      double x,
      double y,
      double w,
      double h,
      String value, {
      double points = 8,
      bool bold = false,
      bool center = false,
      bool border = true,
    }) {
      if (border) canvas.drawRect(ui.Rect.fromLTWH(x, y, w, h), line);
      if (value.isEmpty) return;
      final painter = TextPainter(
        text: TextSpan(
          text: value.replaceAll(RegExp(r'[\r\n]+'), ' '),
          style: TextStyle(
            fontFamily: 'Arial',
            fontFamilyFallback: const ['Roboto', 'sans-serif'],
            fontSize: points * 4,
            color: const ui.Color(0xff000000),
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final scale = math.min(
        25.4 / (72 * 4),
        math.min((w - 2) / math.max(1, painter.width), h / painter.height),
      );
      canvas.save();
      canvas.translate(
        x + (center ? (w - painter.width * scale) / 2 : 1),
        y + (h - painter.height * scale) / 2,
      );
      canvas.scale(scale);
      painter.paint(canvas, ui.Offset.zero);
      canvas.restore();
      painter.dispose();
    }

    void qr(String payload, double x, double y, double side) {
      final bars = Barcode.qrCode()
          .make(payload, width: 1000, height: 1000, drawText: false)
          .whereType<BarcodeBar>()
          .where((bar) => bar.black)
          .toList();
      final module = bars.map((bar) => bar.width).reduce(math.min);
      final scale = side / (1000 + 8 * module);
      final margin = 4 * module * scale;
      final ink = ui.Paint()..isAntiAlias = false;
      for (final bar in bars) {
        canvas.drawRect(
          ui.Rect.fromLTRB(
            x + margin + bar.left * scale,
            y + margin + bar.top * scale,
            x + margin + bar.right * scale,
            y + margin + bar.bottom * scale,
          ),
          ink,
        );
      }
    }

    for (double x = 5; x < 143; x += 1.7) {
      for (final y in [5.0, 100.0]) {
        canvas.drawLine(
          ui.Offset(x, y),
          ui.Offset(math.min(x + 1, 143), y),
          line,
        );
      }
    }
    for (double y = 5; y < 100; y += 1.7) {
      for (final x in [5.0, 143.0]) {
        canvas.drawLine(
          ui.Offset(x, y),
          ui.Offset(x, math.min(y + 1, 100)),
          line,
        );
      }
    }
    cell(
      8,
      8,
      132,
      8,
      ListenerConstants.labelCompanyName,
      points: 10,
      center: true,
    );
    cell(8, 16, 36, 11, 'ASSY NO');
    cell(44, 16, 96, 11, label['assy']!, points: 14, bold: true);
    cell(8, 27, 36, 7, 'REF P/NO');
    cell(44, 27, 96, 7, isMerge ? '' : label['ref_pno']!);
    cell(8, 34, 36, 9, 'ASSY NAME');
    cell(44, 34, 96, 9, label['assy_name']!, points: 10, bold: true);
    cell(8, 43, 85, 5, 'QTY', points: 7, center: true);
    cell(93, 43, 47, 5, 'BARCODE', points: 7, center: true);
    cell(
      8,
      48,
      85,
      26,
      label['quantity']!,
      points: 34,
      bold: true,
      center: true,
    );
    cell(93, 48, 47, 26, '');
    qr(label['payload']!, 107, 50, 19);
    cell(93, 69, 47, 4, label['box']!, points: 6, center: true, border: false);
    cell(8, 74, 36, 5, 'SIGN/NIK', points: 7, center: true);
    cell(
      44,
      74,
      49,
      5,
      isMerge || index == 0 ? 'INVOICE NUMBER' : 'BOX REFERENCE',
      points: 7,
      center: true,
    );
    cell(93, 74, 47, 5, 'RECEIVING DATE', points: 7, center: true);
    cell(8, 79, 36, 14, '');
    cell(44, 79, 49, 14, '');
    cell(93, 79, 47, 14, '');
    if (!isMerge && index == 1) {
      qr(labels.first['payload']!, 46, 80.5, 11);
      cell(58, 79, 34, 14, labels.first['box']!, points: 6, border: false);
    }
    line.strokeWidth = 0.5;
    canvas.drawRect(const ui.Rect.fromLTWH(8, 8, 132, 85), line);
    cell(
      121,
      94,
      19,
      4,
      'PAGE ${index + 1}/2',
      points: 6,
      center: true,
      border: false,
    );
  }
}
