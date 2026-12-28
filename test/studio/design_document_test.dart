import 'dart:convert';

import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

import '../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final anchor = Anchor(
    part: 'front',
    position: Vector3(0, 0.1, 0.12),
    normal: Vector3(0, 0, 1),
    turn: 0.5,
  );
  const text = TextContent(
    text: 'Hello\nthere',
    font: 'Lato',
    color: Color(0xffF58A2B),
    align: TextAlign.left,
  );

  Future<StudioModel> newDesign([String id = 'tshirt']) async =>
      StudioModel()..start((await Catalog.load()).product(id));

  test('a design is the same after saving and opening', () async {
    final model = await newDesign('hoodie');
    model
      ..setColor(const Color(0xff1E454E))
      ..setFabric('cotton')
      ..add(text, anchor, 0.3)
      ..add(
        const PictureContent(
          type: 'icon',
          asset: 'assets/images/icons_fish-bones1.png',
          color: Color(0xff000000),
        ),
        anchor,
        0.1,
      )
      ..add(model.addImage(testPicture), anchor, 0.2);
    model.update(model.selected!.copyWith(print: PrintLook.flat, opacity: 0.5));

    final json = jsonEncode(model.design.toJson());
    final opened =
        DesignDocument.fromJson(jsonDecode(json) as Map<String, dynamic>);
    expect(jsonEncode(opened.toJson()), json);
    expect(opened.elements, hasLength(3));
    expect((opened.elements.first.content as TextContent).text, text.text);
    expect(opened.elements.last.print, PrintLook.flat);
    expect(opened.imageFiles, {
      (model.design.elements.last.content as ImageContent).file,
    });
  });

  test('a design from a newer app is refused, not misread', () async {
    final json = (await newDesign()).design.toJson()..['schema'] = 99;
    expect(() => DesignDocument.fromJson(json), throwsFormatException);
  });

  test('the same photo is kept once', () async {
    final model = await newDesign();
    final first = model.addImage(testPicture);
    expect(model.addImage(testPicture).file, first.file);
    expect(model.images, isEmpty, reason: 'it is not on the product yet');
    model.add(first, anchor, 0.2);
    expect(model.images.values.single, testPicture);
  });

  test('elements can be changed, reordered, copied and removed', () async {
    final model = await newDesign();
    model
      ..add(text, anchor, 0.2)
      ..add(text, anchor, 0.2);
    final [first, second] = model.design.elements;
    expect(first.id, isNot(second.id));
    expect(model.selected!.id, second.id);

    model.moveLayer(second, -1);
    expect(model.design.elements.first.id, second.id);
    expect(model.canMove(second, -1), isFalse);

    model.duplicate([second], [anchor]);
    expect(model.design.elements, hasLength(3));
    expect(model.selected!.id, model.design.elements.last.id);

    model.update(second.copyWith(width: 9));
    expect(model.design.elements.first.width, DesignElement.maxWidth);

    model.removeAll(model.selection);
    expect(model.design.elements, hasLength(2));
    expect(model.selected, isNull);
  });

  test('everything about an element is saved', () async {
    final model = await newDesign();
    final photo = model.addImage(testPicture, original: 'before');
    model
      ..addImage(testPicture)
      ..add(photo, anchor, 0.2)
      ..add(
        const DrawingContent(
          aspect: 0.5,
          strokes: [
            Stroke(
              points: [Offset(0.1, 0.1), Offset(0.9, 0.4)],
              color: Color(0xffE4474B),
              width: 0.05,
            ),
          ],
        ),
        anchor,
        0.2,
      )
      ..add(
        const QrContent(data: 'https://example.com', color: Color(0xff000000)),
        anchor,
        0.1,
      );
    model.update(
      model.design.elements.first.copyWith(
        visible: false,
        locked: true,
        effects: const Effects(
          crop: Rect.fromLTRB(0.1, 0.2, 0.9, 1),
          filter: PhotoFilter.sepia,
          brightness: 0.2,
          contrast: -0.3,
          saturation: 1,
          gradient: TwoColors(Color(0xff000000), Color(0xffFFFFFF), angle: 45),
          flipX: true,
          flipY: true,
          mask: MaskShape.heart,
          border: Outline(color: Color(0xff123456), width: 0.02),
          shadow: DropShadow(color: Color(0xff000000)),
          repeat: Repeat(columns: 4, rows: 2, isShifted: true),
        ),
      ),
    );
    model.group({for (final element in model.design.elements) element.id});

    final json = jsonEncode(model.design.toJson());
    final opened =
        DesignDocument.fromJson(jsonDecode(json) as Map<String, dynamic>);
    expect(jsonEncode(opened.toJson()), json);
    final [first, second, third] = opened.elements;
    expect(first.effects.toJson(), hasLength(12));
    expect((first.visible, first.locked), (false, true));
    expect({first.group, second.group, third.group}, hasLength(1));
    expect(first.group, isNotNull);
    expect(opened.imageFiles, {photo.file, 'before'});
  });

  test('elements without the new settings are written as before', () async {
    final model = await newDesign();
    model.add(text, anchor, 0.2);
    final json = model.design.elements.single.toJson();
    expect(json.keys, isNot(contains('effects')));
    expect(json.keys, isNot(contains('group')));
    final element = DesignElement.fromJson(json);
    expect(element.effects.toJson(), isEmpty);
    expect(element.group, isNull);
  });

  test('a group is selected, copied and removed as one', () async {
    final model = await newDesign();
    for (var i = 0; i < 4; i++) {
      model.add(text, anchor, 0.2);
    }
    final [a, b, c, d] = [for (final e in model.design.elements) e.id];
    Set<String> selection() => {for (final e in model.selection) e.id};

    model.group({a, b, c});
    model.select(b);
    expect(selection(), {a, b, c});
    model.select(b, alone: true);
    expect(selection(), {b});
    model
      ..select(a)
      ..update(model.design.elements[2].copyWith(locked: true));
    expect(selection(), {a, b});

    model.duplicate(model.selection, [anchor, anchor]);
    expect(model.design.elements, hasLength(6));
    expect(model.selection, hasLength(2));
    expect(selection().intersection({a, b, c, d}), isEmpty);

    model.removeAll(model.selection);
    model.ungroup(model.design.elements.first.group!);
    expect(model.design.elements.map((e) => e.group), everyElement(isNull));
    model.reorder(0, 3);
    expect([for (final e in model.design.elements) e.id], [b, c, d, a]);
  });

  test('a design knows whether it would be lost', () async {
    final catalog = await Catalog.load();
    final model = StudioModel()..start(catalog.product('tshirt'));
    expect(model.hasUnsavedWork, isFalse, reason: 'nothing is on it yet');
    model.add(text, anchor, 0.2);
    expect(model.hasUnsavedWork, isTrue);
    model.markSaved();
    expect(model.hasUnsavedWork, isFalse);
    model.start(catalog.product('tshirt'));
    expect(model.design.elements, isEmpty);
  });

  test('style and size are saved, and designs without them still open',
      () async {
    final catalog = await Catalog.load();
    final hoodie = catalog.product('hoodie');
    final model = StudioModel()..start(hoodie);
    model
      ..setStyle(hoodie.style('zip_up'), [])
      ..setSize('L');
    final json = model.design.toJson();
    final opened = DesignDocument.fromJson(json);
    expect((opened.style, opened.size), ('zip_up', 'L'));

    (json['product'] as Map)
      ..remove('style')
      ..remove('size');
    final old = DesignDocument.fromJson(json);
    expect((old.style, old.size), (null, null));
    expect(hoodie.style(old.style).id, 'pullover');
  });

  test('no size has invented measurements', () async {
    // Remove this when real products have been measured.
    for (final product in (await Catalog.load()).products) {
      for (final style in product.styles) {
        expect(style.measurements, isEmpty);
      }
    }
  });

  test('every product has a model and textures', () async {
    final catalog = await Catalog.load();
    for (final product in catalog.products) {
      expect(product.colors.toSet(), hasLength(product.colors.length));
      expect(Product.inStudio(product.id).name, product.name);
      for (final style in product.styles) {
        final garment = await catalog.garment(style);
        expect(garment.partIndexOf('front'), greaterThanOrEqualTo(0));
        await rootBundle.load(style.picture);
        await rootBundle.load(style.entrancePicture);
        expect(
          (garment.max - garment.min).distanceTo(style.extent),
          lessThan(0.002),
          reason: 'extent of ${style.model}',
        );
        for (final MapEntry(:key, :value) in style.overlays.entries) {
          expect(garment.partIndexOf(key), greaterThanOrEqualTo(0));
          expect(garment.partIndexOf(value), greaterThanOrEqualTo(0));
        }
      }
    }
  });
}
