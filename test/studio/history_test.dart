import 'dart:convert';
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/history.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/surface/picture_sheet.dart';
import 'package:custom_craft/studio/ui/export_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Anchor at(double x) => Anchor(
        part: 'front',
        position: Vector3(x, 0.1, 0.12),
        normal: Vector3(0, 0, 1),
      );
  const text = TextContent(text: 'Hi', font: 'Lato', color: Colors.red);

  Future<StudioModel> newDesign() async =>
      StudioModel()..start((await Catalog.load()).product('tshirt'));

  List<String> labels(StudioModel model) =>
      [for (final step in model.history.steps) step.label];

  /// Without the time of the last change, which moves on.
  String look(DesignDocument design) =>
      jsonEncode(design.toJson()..remove('updatedAt'));

  test('every kind of change can be undone and redone', () async {
    final model = await newDesign();
    final looks = [look(model.design)];
    void step(void Function() change) {
      change();
      looks.add(look(model.design));
    }

    step(() => model.add(text, at(0), 0.2));
    step(() => model.add(text, at(0.05), 0.2));
    step(() => model.update(model.selected!.copyWith(anchor: at(0.1))));
    step(() => model.update(model.selected!.copyWith(width: 0.3)));
    step(() => model.update(model.selected!.copyWith(opacity: 0.5)));
    step(() => model.moveLayer(model.selected!, -1));
    step(() => model.setColor(Colors.black));
    step(() => model.setFabric('other'));
    step(() => model.setSize('L'));
    step(() => model.duplicate([model.selected!], [at(0.02)]));
    step(() => model.removeAll([model.selected!]));
    expect(labels(model), [
      'Start',
      'Add Hi',
      'Add Hi',
      'Move Hi',
      'Resize Hi',
      'Opacity of Hi',
      'Order of layers',
      'Color of the product',
      'Fabric',
      'Size',
      'Add Hi',
      'Delete Hi',
    ]);
    for (var i = looks.length - 1; i >= 0; i--) {
      model.goTo(i);
      expect(look(model.design), looks[i], reason: labels(model)[i]);
    }
    for (var i = 0; i < looks.length; i++) {
      model.goTo(i);
      expect(look(model.design), looks[i], reason: labels(model)[i]);
    }
    expect(model.isSaved, isFalse);
  });

  test('a change after undo drops what was undone', () async {
    final model = await newDesign()
      ..add(text, at(0), 0.2)
      ..setColor(Colors.black)
      ..goTo(1)
      ..setSize('M');
    expect(labels(model), ['Start', 'Add Hi', 'Size']);
    expect(model.history.canRedo, isFalse);
  });

  test('a drag is one step, and none when it ends where it began', () async {
    final model = await newDesign()
      ..add(text, at(0), 0.2);
    final before = model.selected!;
    model.history.isHeld = true;
    for (var i = 1; i < 30; i++) {
      model.update(before.copyWith(anchor: at(i / 100)));
    }
    model.history.isHeld = false;
    expect(labels(model), ['Start', 'Add Hi', 'Move Hi']);

    final after = model.selected!;
    model.history.isHeld = true;
    model
      ..update(after.copyWith(anchor: at(0.02)))
      ..update(after);
    model.history.isHeld = false;
    expect(model.history.length, 3);
  });

  test('the history has an end', () async {
    final model = await newDesign();
    for (var i = 0; i < History.maxSteps + 50; i++) {
      model.setSize('$i');
    }
    expect(model.history.length, History.maxSteps);
    model.goTo(0);
    expect(model.design.size, '50');
  });

  test('pictures get no larger than devices can make', () {
    for (var count = 1; count <= 5; count++) {
      for (final height in [1024, 2048, 4096]) {
        final (:columns, :rows, :cell) = layoutFor(count, height);
        expect(columns * rows, greaterThanOrEqualTo(count));
        expect(cell.width * columns, lessThanOrEqualTo(maxPicture));
        expect(cell.height * rows, lessThanOrEqualTo(maxPicture));
        expect(cell.width / cell.height, closeTo(pictureAspect, 0.002));
      }
    }
    expect(layoutFor(1, 4096).cell.height, 4096);
  });

  test('a picture is see-through unless it has a background', () async {
    Future<int> alphaOf(Decoration? background) async {
      final sheet = PictureSheet(1, 64, background: background);
      final recorder = ui.PictureRecorder();
      Canvas(recorder);
      final size = sheet.cell;
      sheet.add(
        await recorder
            .endRecording()
            .toImage(size.width.round(), size.height.round()),
      );
      final image = await sheet.finish();
      expect((image.width, image.height), (53, 64));
      return (await image.toByteData())!.getUint8(3);
    }

    expect(await alphaOf(null), 0);
    expect(await alphaOf(const BoxDecoration(color: Colors.white)), 255);
  });

  test('file names work on every device', () {
    expect(fileName('Beach / Sun: 2027?', 'My view'), 'beach-sun-2027-my-view');
    expect(fileName('قميص', 'Front'), 'قميص-front');
  });
}
