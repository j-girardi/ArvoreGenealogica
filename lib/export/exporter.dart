import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Gera PNG e PDF a partir do RepaintBoundary que envolve a árvore inteira.
/// Como o boundary fica dentro do zoom, a imagem sai completa e no tamanho
/// real, qualquer que seja o zoom na tela.
class TreeExporter {
  static const _maxSide = 8000.0;
  static const _maxPixels = 40e6;

  static Future<Uint8List> capturePng(RenderRepaintBoundary boundary) async {
    final size = boundary.size;
    final ratio = [
      3.0,
      _maxSide / math.max(size.width, size.height),
      math.sqrt(_maxPixels / (size.width * size.height)),
    ].reduce(math.min);
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  static String fileName(String treeName, String ext) {
    final safe = treeName
        .trim()
        .replaceAll(RegExp(r'[^\w\-À-ÿ ]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    return '${safe.isEmpty ? 'arvore' : safe}.$ext';
  }

  static Future<void> sharePng(Uint8List png, String treeName) async {
    final name = fileName(treeName, 'png');
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
      fileNameOverrides: [name],
      subject: treeName,
    ));
  }

  /// A fonte padrão do PDF só tem Latin-1 (cobre os acentos do português).
  /// Troca a pontuação tipográfica que os teclados inserem e descarta o resto
  /// (emoji etc.), que faria a geração do PDF falhar.
  static String pdfSafeText(String text) {
    const replacements = {
      '‘': "'", '’': "'", '‚': "'", '‛': "'", '“': '"', '”': '"', '„': '"',
      '–': '-', '—': '-', '−': '-', '…': '...', '•': '·', '\u00A0': ' ',
    };
    final out = StringBuffer();
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      final mapped = replacements[ch] ?? ch;
      if (mapped.runes.every((r) => r <= 0xFF)) out.write(mapped);
    }
    return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static Future<Uint8List> buildPdf(Uint8List png, String treeName) async {
    final image = pw.MemoryImage(png);
    final landscape = (image.width ?? 1) >= (image.height ?? 1);
    final doc = pw.Document(title: treeName);
    doc.addPage(
      pw.Page(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              pdfSafeText(treeName),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
            pw.Expanded(
              child: pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<void> sharePdf(Uint8List png, String treeName) async {
    final bytes = await buildPdf(png, treeName);
    await Printing.sharePdf(bytes: bytes, filename: fileName(treeName, 'pdf'));
  }
}
