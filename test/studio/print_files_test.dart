import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:custom_craft/studio/surface/print_files.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Ray, Vector3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Garment load(String name, [Map<String, String> overlays = const {}]) =>
      Garment.fromGlb(
        File('assets/models/$name.glb').readAsBytesSync(),
        overlays: overlays,
      );
  final tshirt = load('tshirt');

  /// 200 x 100 pixels, red on the left and green on the right.
  Future<Uint8List> photo() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawRect(
        const Rect.fromLTWH(0, 0, 100, 100),
        Paint()..color = const Color(0xffff0000),
      )
      ..drawRect(
        const Rect.fromLTWH(100, 0, 100, 100),
        Paint()..color = const Color(0xff00ff00),
      );
    final image = await recorder.endRecording().toImage(200, 100);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  /// An element where somebody at [from] looks at the product.
  DesignElement element(
    Garment garment,
    Vector3 from,
    Vector3 to, {
    double width = 0.1,
    double turn = 0,
    double opacity = 1,
    bool visible = true,
  }) =>
      DesignElement(
        id: '$from$to$turn',
        name: 'Photo',
        content: const ImageContent('photo'),
        anchor: garment.anchorOn(
          garment.raycast(
            Ray.originDirection(from, (to - from)..normalize()),
          )!,
          turn: turn,
        ),
        width: width,
        opacity: opacity,
        visible: visible,
      );

  Future<PrintFiles> filesOf(
    Garment garment,
    List<DesignElement> elements,
  ) =>
      PrintFiles.of(
        DesignDocument(
          id: '1',
          name: 'Test',
          createdAt: DateTime(2027),
          updatedAt: DateTime(2027),
          productId: 'tshirt',
          modelVersion: 1,
          color: Colors.black,
          fabric: 'cotton',
          elements: elements,
        ),
        garment,
        (_) => photo(),
      );

  final front = Vector3(0, 0.05, 2);
  final chest = Vector3(0, 0.05, 0);

  Future<Color Function(double x, double y)> read(ui.Image image) async {
    final data = (await image.toByteData())!;
    return (x, y) {
      final i = ((y * image.height).floor() * image.width +
              (x * image.width).floor()) *
          4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    };
  }

  test('makes a flat picture with exact size and see-through cloth', () async {
    final files = await filesOf(tshirt, [element(tshirt, front, chest)]);
    final area = files.areas.single;
    expect(area.label, 'Front');
    expect(area.notes, isEmpty);
    expect(area.bounds.width, closeTo(0.1, 0.001));
    expect(area.bounds.height, closeTo(0.05, 0.001));
    expect(area.photos.single.pixelsPerMetre, closeTo(2000, 1));

    // 25.4 cm at 300 dots per inch.
    final size = PrintFiles.pixelsFor(area, 25.4, 300);
    expect(size.width, 3000);
    final image = await files.draw(area, size.width);
    expect(image.width, 3000);
    expect(image.height, closeTo(1500, 30));
    final at = await read(image);
    // Upright and not mirrored, in the plain colours of the source.
    expect(at(0.2, 0.5), const Color(0xffff0000));
    expect(at(0.8, 0.5), const Color(0xff00ff00));
  });

  test('keeps everything at its place, with nothing in between', () async {
    final files = await filesOf(tshirt, [
      element(tshirt, front, chest),
      element(
        tshirt,
        Vector3(0.1, -0.15, 2),
        Vector3(0.1, -0.15, 0),
        turn: math.pi / 2,
      ),
      element(tshirt, Vector3(0, 0, -2), Vector3.zero()),
      element(tshirt, front, chest, visible: false, width: 0.5),
    ]);
    expect(files.areas.map((area) => area.label), ['Front', 'Back']);
    final area = files.areas.first;
    final at = await read(await files.draw(area, 600));
    expect(at(0.05, 0.05), const Color(0xffff0000));
    expect(at(0.1, 0.9).a, 0);
    // Turned to the left, the right end is at the top.
    expect(at(0.9, 0.95), const Color(0xffff0000));
    final back = await read(await files.draw(files.areas.last, 600));
    expect(back(0.2, 0.5), const Color(0xffff0000));
  });

  test('straightens prints on sleeves', () async {
    final files = await filesOf(tshirt, [
      element(tshirt, Vector3(2, 0.3, 0), Vector3(0.28, 0.14, 0), width: 0.06),
    ]);
    final area = files.areas.single;
    expect(area.label, 'Left sleeve');
    expect(area.bounds.width / area.bounds.height, closeTo(2, 0.06));
    final at = await read(await files.draw(area, 300));
    expect(at(0.2, 0.5), const Color(0xffff0000));
  });

  test('puts prints on a pocket with the front behind it', () async {
    final hoodie = load('hoodie', {'pocket': 'front'});
    final files = await filesOf(hoodie, [
      element(hoodie, front, Vector3(0, 0, 0)),
      element(hoodie, Vector3(0, -0.28, 2), Vector3(0, -0.28, 0)),
    ]);
    final area = files.areas.single;
    expect(area.label, 'Front');
    expect(area.notes, contains(PrintNote.pocket));
    expect(area.bounds.height, closeTo(0.36, 0.05));
  });

  test('warns about seams, edges and see-through parts', () async {
    final files = await filesOf(tshirt, [
      element(tshirt, front, chest, width: 0.6),
      element(
        tshirt,
        Vector3(0, -0.3, 2),
        Vector3(0, -0.3, 0),
        width: 0.3,
        opacity: 0.5,
      ),
    ]);
    expect(
      files.areas.first.notes,
      containsAll([PrintNote.seam, PrintNote.edge, PrintNote.soft]),
    );
  });

  test('does not make more pixels than devices can', () async {
    final files = await filesOf(tshirt, [element(tshirt, front, chest)]);
    final size = PrintFiles.pixelsFor(files.areas.single, 60, 300);
    expect(size.width, PrintFiles.mostPixels);
  });

  test('writes the size of the print into the file', () async {
    final png = await photo();
    final done = pngForPrint(png, 11811);
    expect(done.length, png.length + 21);
    final data = ByteData.sublistView(done);
    expect(String.fromCharCodes(done.sublist(37, 41)), 'pHYs');
    expect(data.getUint32(41), 11811);
    // Calculated by another program.
    expect(data.getUint32(50), 0x78a53f76);
    final codec = await ui.instantiateImageCodec(done);
    expect((await codec.getNextFrame()).image.width, 200);
  });
}
