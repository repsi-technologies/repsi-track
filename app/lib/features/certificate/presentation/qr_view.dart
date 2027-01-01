import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// A QR code, black on white with the empty edge that cameras need.
class QrView extends StatelessWidget {
  const QrView({super.key, required this.data, this.size = 148});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'QR code with the link to check this certificate',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _QrPainter(
        QrImage(
          QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
        ),
        data,
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image, this.data);
  final QrImage image;
  final String data;
  static const _edge = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final n = image.moduleCount;
    final cell = size.width / (n + _edge * 2);
    final black = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!image.isDark(y, x)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (x + _edge) * cell,
            (y + _edge) * cell,
            // Without the overlap thin white lines show between the cells.
            cell + 0.3,
            cell + 0.3,
          ),
          black,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
