import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/files.dart';
import '../core/theme.dart';

/// A list drawn as a table picture, the same as apps/web/lib/table-image.ts.
class TableImage {
  const TableImage({required this.title, required this.columns, required this.amounts, required this.rows, required this.total});
  final String title;
  final List<String> columns, total;
  final List<List<String>> rows;

  /// How many columns at the end hold amounts, which line up on the right.
  final int amounts;

  static const _perImage = 40; // longer lists become several pictures, so each stays readable
  static const _scale = 2.0, _margin = 24.0, _pad = 12.0, _maxColumn = 220.0;

  /// PNG files. The total is at the end of the last one.
  Future<List<Uint8List>> render() async => [
    for (var i = 0; i < rows.length; i += _perImage)
      await _draw(rows.sublist(i, min(i + _perImage, rows.length)), last: i + _perImage >= rows.length),
  ];

  static TextPainter _text(String text, {bool bold = false, double size = 15, Color color = AppColors.ink, TextAlign align = TextAlign.left}) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontFamily: 'Figtree', fontSize: size, fontWeight: bold ? FontWeight.w600 : FontWeight.w400, color: color),
    ),
    textDirection: TextDirection.ltr,
    textAlign: align,
  );

  Future<Uint8List> _draw(List<List<String>> rows, {required bool last}) async {
    final all = [columns, ...rows, if (last) total];
    bool isTotal(int i) => last && i == all.length - 1;
    final cells = [
      for (final (i, row) in all.indexed)
        [
          for (final (n, text) in row.indexed)
            _text(
              text,
              bold: i == 0 || isTotal(i),
              color: i == 0 ? Colors.white : AppColors.ink,
              align: n >= columns.length - amounts ? TextAlign.right : TextAlign.left,
            )..layout(maxWidth: _maxColumn),
        ],
    ];
    final heading = _text(title, bold: true, size: 20)..layout();
    final widths = [for (var n = 0; n < columns.length; n++) cells.map((r) => r[n].width).reduce(max).ceilToDouble() + _pad * 2];
    final heights = [for (final r in cells) r.map((c) => c.height).reduce(max).ceilToDouble() + 20];
    double sum(List<double> v) => v.fold(0, (a, b) => a + b);
    const top = 64.0;
    final size = Size(max(sum(widths), heading.width) + _margin * 2, top + sum(heights) + _margin);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_scale);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    heading.paint(canvas, Offset(_margin, 38 - heading.height / 2));
    final line = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.stroke;
    var y = top;
    for (final (i, row) in cells.indexed) {
      var x = _margin;
      for (final (n, cell) in row.indexed) {
        final box = Rect.fromLTWH(x, y, widths[n], heights[i]);
        final fill = i == 0
            ? AppColors.brand
            : isTotal(i)
            ? AppColors.brandSoft
            : Colors.white;
        canvas
          ..drawRect(box, Paint()..color = fill)
          ..drawRect(box, line);
        final left = n >= columns.length - amounts ? box.right - _pad - cell.width : box.left + _pad;
        cell.paint(canvas, Offset(left, box.center.dy - cell.height / 2));
        x += widths[n];
      }
      y += heights[i];
    }
    for (final painter in [heading, for (final r in cells) ...r]) {
      painter.dispose();
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage((size.width * _scale).ceil(), (size.height * _scale).ceil());
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }
}

/// Shares the whole list as a picture of a table, through WhatsApp or any other app.
class ShareTableButton extends StatefulWidget {
  const ShareTableButton(this.table, {super.key, required this.file});
  final TableImage table;
  final String file;
  @override
  State<ShareTableButton> createState() => _ShareTableButtonState();
}

class _ShareTableButtonState extends State<ShareTableButton> {
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final origin = shareOrigin(context);
    try {
      final images = await widget.table.render();
      await shareFiles(
        [for (final (i, bytes) in images.indexed) (name: '${widget.file}${images.length > 1 ? '-${i + 1}' : ''}.png', bytes: bytes)],
        'image/png',
        widget.table.title,
        origin,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.debit));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _busy ? null : _share,
    icon: _busy
        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(Icons.share_outlined, size: 20),
    label: const Text('Share'),
  );
}
