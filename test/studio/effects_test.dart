import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/features/design/tools/photo_palette.dart';
import 'package:custom_craft/studio/library/library.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/background_remover.dart';
import 'package:custom_craft/studio/surface/effect_painter.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/studio/surface/photo_import.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

const _red = Color(0xffff0000);
const _blue = Color(0xff0000ff);
const _clear = Color(0x00000000);

/// Reads single pixels.
class Pixels {
  Pixels(this.width, this.height, this._data);

  static Future<Pixels> of(ui.Image image) async => Pixels(
        image.width,
        image.height,
        (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!,
      );

  final int width;
  final int height;
  final ByteData _data;

  /// At a share of the width and the height.
  Color at(double x, double y) {
    final i = ((y * height).floor() * width + (x * width).floor()) * 4;
    int channel(int k) => _data.getUint8(i + k);
    return Color.fromARGB(channel(3), channel(0), channel(1), channel(2));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Red on the left and blue on the right, 200 by 100.
  Future<ui.Image> photo() => record(
        200,
        100,
        (canvas) => canvas
          ..drawColor(_red, BlendMode.src)
          ..drawRect(
            const Rect.fromLTWH(100, 0, 100, 100),
            Paint()..color = _blue,
          ),
      );

  Future<(Pixels, double)> after(Effects effects) async {
    final (image, spread) =
        await applyEffects(effects, await photo(), longestSide: 2048);
    return (await Pixels.of(image), spread);
  }

  DesignElement elementOf(ElementContent content, [Effects? effects]) =>
      DesignElement(
        id: '1',
        name: '',
        content: content,
        anchor: Anchor(
          part: 'front',
          position: Vector3.zero(),
          normal: Vector3(0, 0, 1),
        ),
        width: 0.1,
        effects: effects ?? Effects.none,
      );

  test('crop and flip choose the right side', () async {
    final (plain, spread) = await after(Effects.none);
    expect((plain.width, plain.height, spread), (200, 100, 1));
    expect(plain.at(0.1, 0.5), _red);

    final (flipped, _) = await after(const Effects(flipX: true));
    expect(flipped.at(0.1, 0.5), _blue);

    final (cropped, _) =
        await after(const Effects(crop: Rect.fromLTRB(0.6, 0, 1, 0.5)));
    expect((cropped.width, cropped.height), (80, 50));
    expect(cropped.at(0.1, 0.5), _blue);
  });

  test('a mask cuts the corners off the middle of the photo', () async {
    final (pixels, _) = await after(const Effects(mask: MaskShape.circle));
    expect((pixels.width, pixels.height), (100, 100));
    expect(pixels.at(0.02, 0.02), _clear);
    expect(pixels.at(0.2, 0.5), _red);
    expect(pixels.at(0.8, 0.5), _blue);
  });

  test('a border and a shadow lie around the element', () async {
    const green = Color(0xff00ff00);
    final (framed, spread) =
        await after(const Effects(border: Outline(color: green, width: 0.1)));
    expect((framed.width, framed.height), (220, 120));
    expect(spread, closeTo(1.1, 1e-9));
    expect(framed.at(0.02, 0.5), green);
    expect(framed.at(0.98, 0.5), green);
    expect(framed.at(0.2, 0.5), _red);

    final (shaded, _) = await after(
      const Effects(shadow: DropShadow(color: green, distance: 0.1, blur: 0)),
    );
    expect(shaded.at(0.5, 0.94).g, closeTo(1, 0.02));
    expect(shaded.at(0.5, 0.94).a, closeTo(0.6, 0.02));
    expect(shaded.at(0.5, 0.02), _clear);
  });

  test('a filter, the sliders and a gradient change the colours', () async {
    final (mono, _) = await after(const Effects(filter: PhotoFilter.mono));
    final grey = mono.at(0.1, 0.5);
    expect((grey.r - grey.b).abs(), lessThan(0.01));
    final (invert, _) = await after(const Effects(filter: PhotoFilter.invert));
    expect(invert.at(0.1, 0.5), const Color(0xff00ffff));
    final (bright, _) = await after(const Effects(brightness: 1));
    expect(bright.at(0.1, 0.5).g, closeTo(90 / 255, 0.02));
    final (faded, _) = await after(
      const Effects(gradient: TwoColors(_red, _blue, angle: 90)),
    );
    expect(faded.at(0.5, 0.05).r, greaterThan(0.9));
    expect(faded.at(0.5, 0.95).b, greaterThan(0.9));
  });

  test('a pattern repeats, and its second row can be shifted', () async {
    const repeat = Repeat(columns: 2, rows: 2, gap: 0.5);
    final (pixels, _) = await after(const Effects(repeat: repeat));
    expect((pixels.width, pixels.height), (500, 300));
    expect(pixels.at(0.05, 0.1), _red);
    expect(pixels.at(0.5, 0.1), _clear);
    expect(pixels.at(0.65, 0.9), _red);
    final (shifted, _) =
        await after(Effects(repeat: repeat.copyWith(isShifted: true)));
    expect(shifted.width, 650);
    expect(shifted.at(0.05, 0.1), _red);
    expect(shifted.at(0.05, 0.9), _clear);
  });

  test('effects keep the scale of what an element shows', () async {
    final image = await photo();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final pictures = ElementPictures((_) async => png!.buffer.asUint8List());
    final element = elementOf(const ImageContent('photo'));
    await pictures.pictureOf(element);
    expect(pictures.aspectOf(element), 0.5);

    final cropped = pictures.withEffects(
      element,
      const Effects(crop: Rect.fromLTRB(0, 0, 0.5, 1)),
    );
    expect(cropped.width, closeTo(0.05, 1e-9));
    expect(pictures.aspectOf(cropped), 1);
    final back = pictures.withEffects(cropped, Effects.none);
    expect(back.width, closeTo(0.1, 1e-9));
    pictures.dispose();
  });

  test('a plain background becomes clear, the subject stays', () {
    // A dark ring on a light wall, 40 by 40.
    const size = 40;
    final rgba = Uint8List(size * size * 4);
    double fromMiddle(int i) =>
        Offset(i % size - 19.5, i ~/ size - 19.5).distance;
    for (var i = 0; i < size * size; i++) {
      final isRing = fromMiddle(i) > 6 && fromMiddle(i) < 14;
      final noise = i % 5;
      for (var k = 0; k < 3; k++) {
        rgba[i * 4 + k] = (isRing ? 40 : 220) + noise;
      }
      rgba[i * 4 + 3] = 255;
    }
    final remover = BackgroundRemover(rgba, size, size);
    int alphaAt(Uint8List pixels, int x, int y) =>
        pixels[(y * size + x) * 4 + 3];

    final outside = remover.remove(tolerance: 0.1);
    expect(alphaAt(outside, 1, 1), 0);
    expect(alphaAt(outside, 20, 10), 255);
    expect(alphaAt(outside, 20, 20), 255, reason: 'the hole is not outside');
    final inside = remover.remove(tolerance: 0.1, isInsideToo: true);
    expect(alphaAt(inside, 20, 20), 0);
    expect(alphaAt(inside, 20, 10), 255);
    expect(alphaAt(rgba, 1, 1), 255, reason: 'the photo itself is unchanged');
  });

  test('the main colours of a photo are found', () {
    final rgba = Uint8List.fromList([
      for (var i = 0; i < 100; i++)
        ...(i < 60
            ? [250, 250, 250, 255]
            : i < 90
                ? [200, 30, 30, 255]
                : [0, 0, 0, 0]),
    ]);
    final colors = mainColors(rgba);
    expect(colors, hasLength(2));
    expect(colors, contains(const Color(0xffC81E1E)));
  });

  test('a QR code has its corner marks and an empty edge', () async {
    final pictures = ElementPictures((_) async => Uint8List(0));
    final image = await pictures.sourceOf(
      const QrContent(
        data: 'https://example.com/custom-craft',
        color: Color(0xff000000),
        background: Color(0xffffffff),
      ),
    );
    final pixels = await Pixels.of(image);
    final row = [
      for (var x = 0; x < image.width; x++)
        pixels.at((x + 0.5) / image.width, 4.5 / 37) == Colors.black,
    ];
    // Version 3 has 29 squares, and 4 empty ones on both sides.
    final square = image.width ~/ 37;
    expect(row.indexOf(true), square * 4);
    expect(row.sublist(square * 4, square * 11), everyElement(isTrue));
    expect(row[square * 11 + 2], isFalse);
    pictures.dispose();
  });

  test('an SVG file becomes a sharp see-through picture', () async {
    final svg = utf8.encode(
      '<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" '
      'viewBox="0 0 10 5"><rect width="5" height="5" fill="#f00"/></svg>',
    );
    final codec = await ui.instantiateImageCodec(await importPhoto(svg));
    final pixels = await Pixels.of((await codec.getNextFrame()).image);
    expect((pixels.width, pixels.height), (2048, 1024));
    expect(pixels.at(0.2, 0.5), _red);
    expect(pixels.at(0.8, 0.5), _clear);

    final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    expect(await importPhoto(png), same(png));
  });

  group('library', () {
    test('everything in it can be printed', () async {
      final library = await Library.load();
      final pictures = ElementPictures((_) async => Uint8List(0));
      final ids = <String>{};
      for (final items in library.categories.values) {
        for (final (i, item) in items.indexed) {
          expect(ids.add(item.id), isTrue, reason: item.id);
          expect(Library.has(item.id), isTrue);
          // Drawing all icons takes long, and they are all alike.
          if (item is IconItem && i % 12 != 0) continue;
          final image = await pictures.sourceOf(
            PictureContent(type: item.type, asset: item.id, color: _red),
          );
          final data = await image.toByteData();
          var painted = 0;
          for (var p = 0; p < data!.lengthInBytes; p += 4 * 37) {
            if (data.getUint8(p + 3) > 128) painted++;
          }
          final share = painted * 4 * 37 / data.lengthInBytes;
          expect(share, inInclusiveRange(0.02, 1.01), reason: item.id);
        }
      }
      expect(ids.length, greaterThan(1000));
      pictures.dispose();
    });

    test('is searched by name and by category', () async {
      final library = await Library.load();
      final cats = library.find('Cat', 'Shapes');
      expect(cats.map((item) => item.name), contains('Black cat'));
      expect(
        library.find('food  apple', 'Shapes').map((item) => item.name),
        containsAll(['Red apple', 'Green apple']),
      );
      expect(library.find('zzzz-nothing', 'Shapes'), isEmpty);
      expect(library.find(' ', 'Shapes').first.name, 'Circle');
    });
  });
}
