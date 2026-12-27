import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:custom_craft/studio/surface/print_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const size = 512;
  const cloth = Color(0xff204060);
  final garment = Garment.fromGlb(
    File('assets/models/tshirt.glb').readAsBytesSync(),
  );

  Future<ui.Image> filled(Color color) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(color, BlendMode.src);
    return recorder.endRecording().toImage(128, 128);
  }

  Future<ByteData> paint(
    List<(Color, PrintLook, double)> prints, {
    double ink = 1,
  }) async {
    final files = <String, Uint8List>{};
    for (final (i, (color, _, _)) in prints.indexed) {
      final image = await filled(color);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      files['$i'] = data!.buffer.asUint8List();
    }
    final image = await PrintPainter(
      garment,
      ElementPictures((file) async => files[file]!),
    ).paint(
      DesignDocument(
        id: '1',
        name: 'Test',
        createdAt: DateTime(2027),
        updatedAt: DateTime(2027),
        productId: 'tshirt',
        modelVersion: 1,
        color: cloth,
        fabric: 'cotton',
        elements: [
          for (final (i, (_, look, opacity)) in prints.indexed)
            DesignElement(
              id: '$i',
              name: 'Photo',
              content: ImageContent('$i'),
              anchor: Anchor(
                part: 'front',
                position: Vector3(0, 0.1, 0.12),
                normal: Vector3(0, 0, 1),
              ),
              width: 0.1,
              print: look,
              opacity: opacity,
            ),
        ],
      ),
      size: size,
      ink: await filled(Color.fromRGBO(255, 255, 255, ink)),
      inkMetres: 0.04,
    );
    return (await image.toByteData())!;
  }

  /// The colour of the print, and how much of the texture has it.
  (Color, double) printIn(ByteData pixels) {
    final counts = <int, int>{};
    for (var i = 0; i < pixels.lengthInBytes; i += 4) {
      final color = pixels.getUint32(i);
      counts[color] = (counts[color] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final rgba = sorted[1].key;
    return (
      Color.fromARGB(255, rgba >> 24, rgba >> 16 & 255, rgba >> 8 & 255),
      sorted[1].value / (size * size),
    );
  }

  void expectColor(Color actual, Color expected) {
    expect(actual.r, closeTo(expected.r, 0.02));
    expect(actual.g, closeTo(expected.g, 0.02));
    expect(actual.b, closeTo(expected.b, 0.02));
  }

  test('a print has its own colour and its size in cloth', () async {
    final (color, share) =
        printIn(await paint([(Colors.red, PrintLook.flat, 1)]));
    expectColor(color, const Color(0xfff44336));
    final metres = garment.textureMetres;
    expect(share, closeTo(0.1 * 0.1 / (metres * metres), 0.0006));
  });

  test('a soaked print lets the cloth through, not other prints', () async {
    final pixels = await paint(
      [(Colors.white, PrintLook.flat, 1), (Colors.red, PrintLook.fabric, 1)],
      ink: 0.6,
    );
    expectColor(
      printIn(pixels).$1,
      Color.lerp(cloth, const Color(0xfff44336), 0.6)!,
    );
  });

  test('opacity mixes with what is below', () async {
    final pixels = await paint(
      [(Colors.white, PrintLook.flat, 1), (Colors.black, PrintLook.flat, 0.5)],
    );
    expectColor(printIn(pixels).$1, const Color(0xff808080));
  });
}
