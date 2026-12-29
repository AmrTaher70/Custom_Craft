import 'dart:ui' as ui;

import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A colour that is picked has to be the colour that is seen.
void main() {
  testWidgets('2D products get the colour that was chosen', (tester) async {
    await tester.runAsync(() async {
      for (final product in Catalog.current.products) {
        for (final (picture, grey)
            in product.photos?.sides ?? const <(String, int)>[]) {
          final data = await rootBundle.load(picture);
          final codec =
              await ui.instantiateImageCodec(Uint8List.sublistView(data));
          final image = (await codec.getNextFrame()).image;
          final bytes = (await image.toByteData())!.buffer.asUint8List();
          final cloth = [
            for (var i = 0; i < bytes.length; i += 4 * 7)
              if (bytes[i + 3] > 240)
                (bytes[i] + bytes[i + 1] + bytes[i + 2]) ~/ 3,
          ]..sort();
          image.dispose();
          expect(cloth[cloth.length ~/ 2], closeTo(grey, 3), reason: picture);
        }
      }
    });
  });

  testWidgets('2D shapes and icons get the colour that was chosen',
      (tester) async {
    const color = Color(0xff2B6673);
    final key = GlobalKey();
    for (final picture in [AssetsData.shapes.first, AssetsData.rocket]) {
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: TintedPicture.flat(picture, color: color),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(AssetImage(picture), key.currentContext!),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final box = key.currentContext!.findRenderObject()!;
        final image = await (box as RenderRepaintBoundary).toImage();
        final bytes = (await image.toByteData())!;
        image.dispose();
        final seen = {
          for (var i = 0; i < bytes.lengthInBytes; i += 4)
            if (bytes.getUint8(i + 3) == 255) bytes.getUint32(i) >>> 8,
        };
        expect(seen, {0x2B6673}, reason: picture);
      });
    }
  });
}
