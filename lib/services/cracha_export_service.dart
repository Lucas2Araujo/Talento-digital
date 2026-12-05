import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Serviço leve para capturar o crachá do aluno em PNG e gerar PDF 1.4 válido
/// em Dart puro (zero dependências pesadas, 100% compatível com 2GB RAM / offline).
class CrachaExportService {
  /// Captura o widget envolvido por [boundaryKey] em PNG de alta nitidez.
  static Future<({Uint8List pngBytes, Uint8List rgbaBytes, int width, int height})?>
      capturarCracha(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    try {
      final pngData = await image.toByteData(format: ui.ImageByteFormat.png);
      final rgbaData =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (pngData == null || rgbaData == null) return null;
      return (
        pngBytes: pngData.buffer.asUint8List(),
        rgbaBytes: rgbaData.buffer.asUint8List(),
        width: image.width,
        height: image.height,
      );
    } finally {
      image.dispose();
    }
  }

  /// Gera um arquivo PDF 1.4 de página única centralizando o crachá em tamanho
  /// pronto para impressão (A6 paisagem / retrato proporcional).
  static Uint8List gerarPdfDeRgba({
    required Uint8List rgbaBytes,
    required int width,
    required int height,
  }) {
    // Converte RGBA -> RGB (composição sobre fundo branco)
    final rgb = Uint8List(width * height * 3);
    int dst = 0;
    for (int i = 0; i < rgbaBytes.length; i += 4) {
      final r = rgbaBytes[i];
      final g = rgbaBytes[i + 1];
      final b = rgbaBytes[i + 2];
      final a = rgbaBytes[i + 3];
      if (a == 255) {
        rgb[dst++] = r;
        rgb[dst++] = g;
        rgb[dst++] = b;
      } else {
        final inv = 255 - a;
        rgb[dst++] = ((r * a + 255 * inv) ~/ 255);
        rgb[dst++] = ((g * a + 255 * inv) ~/ 255);
        rgb[dst++] = ((b * a + 255 * inv) ~/ 255);
      }
    }

    // Página A6 em pontos PDF (105mm x 148mm => 298 x 420 pt)
    const double pageW = 298.0;
    const double pageH = 420.0;
    const double margin = 24.0;
    final maxW = pageW - margin * 2;
    final maxH = pageH - margin * 2;
    final aspect = width / height;
    double drawW = maxW;
    double drawH = drawW / aspect;
    if (drawH > maxH) {
      drawH = maxH;
      drawW = drawH * aspect;
    }
    final drawX = (pageW - drawW) / 2;
    final drawY = (pageH - drawH) / 2;

    final contentStream =
        'q ${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} ${drawX.toStringAsFixed(2)} ${drawY.toStringAsFixed(2)} cm /Im0 Do Q\n';
    final contentBytes = ascii.encode(contentStream);

    final out = BytesBuilder(copy: false);
    final offsets = <int>[0]; // objeto 0 reservado

    void writeAscii(String s) => out.add(ascii.encode(s));

    writeAscii('%PDF-1.4\n');
    out.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    // Obj 1: Catalog
    offsets.add(out.length);
    writeAscii('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // Obj 2: Pages
    offsets.add(out.length);
    writeAscii('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

    // Obj 3: Page
    offsets.add(out.length);
    writeAscii(
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(0)} ${pageH.toStringAsFixed(0)}] '
      '/Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>\nendobj\n',
    );

    // Obj 4: Image XObject (RGB)
    offsets.add(out.length);
    writeAscii(
      '4 0 obj\n<< /Type /XObject /Subtype /Image /Width $width /Height $height '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Length ${rgb.length} >>\nstream\n',
    );
    out.add(rgb);
    writeAscii('\nendstream\nendobj\n');

    // Obj 5: Page Content
    offsets.add(out.length);
    writeAscii(
      '5 0 obj\n<< /Length ${contentBytes.length} >>\nstream\n',
    );
    out.add(contentBytes);
    writeAscii('endstream\nendobj\n');

    // XRef table
    final xrefOffset = out.length;
    writeAscii('xref\n0 ${offsets.length}\n');
    writeAscii('0000000000 65535 f \n');
    for (int i = 1; i < offsets.length; i++) {
      writeAscii('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }

    writeAscii(
      'trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );

    return out.toBytes();
  }
}
