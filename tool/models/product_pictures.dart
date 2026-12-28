// Makes the pictures of the 3D products for the lists in the app.
//
//   flutter build web --no-web-resources-cdn -t tool/models/product_pictures.dart
//
// Serve build/web and open it: the browser downloads one PNG for each style of
// the catalog. Cut off the empty borders, save them as WebP and put them in
// assets/images/products/. The pictures that end in _entrance keep their borders
// and get 640 x 640 pixels.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/scene_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;

const _colors = {
  'tshirt': Color(0xffE88B4A),
  'hoodie': Color(0xffDCCDB4),
  'sweatshirt': Color(0xff8FBDB9),
};

Future<void> main() async {
  runApp(const MaterialApp(home: _Pictures()));
}

class _Pictures extends StatefulWidget {
  const _Pictures();

  @override
  State<_Pictures> createState() => _PicturesState();
}

class _PicturesState extends State<_Pictures> {
  String _status = 'Working';

  @override
  void initState() {
    super.initState();
    _make().then(
      (_) => setState(() => _status = 'Done'),
      onError: (Object error) => setState(() => _status = '$error'),
    );
  }

  Future<void> _make() async {
    final catalog = await Catalog.load();
    for (final product in catalog.products) {
      for (final style in product.styles) {
        final model = StudioModel()..start(product);
        final studio = StudioController(
          model: model,
          renderer: SceneRenderer(),
          loadCatalog: () async => catalog,
        );
        await studio.load();
        await studio.changeStyle(style);
        await studio.settled;
        final name = style.model.split('/').last.split('.').first;
        await _save(studio, StudioCamera.entrance, '${name}_entrance');
        model.setColor(_colors[product.id]!);
        await studio.settled;
        await _save(studio, const StudioCamera(yaw: 0.35), name);
        if (product.id == 'sweatshirt') {
          // This product has no photos for the 2D editor.
          model.setColor(Colors.white);
          await studio.settled;
          await _save(studio, const StudioCamera(pitch: 0), '${name}_front');
          await _save(
            studio,
            const StudioCamera(yaw: math.pi, pitch: 0),
            '${name}_back',
          );
        }
        studio.dispose();
      }
    }
  }

  Future<void> _save(
    StudioController studio,
    StudioCamera camera,
    String name,
  ) async {
    final image = await studio.renderer.capture(camera, const Size(900, 900));
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await XFile.fromData(
      data!.buffer.asUint8List(),
      name: '$name.png',
      mimeType: 'image/png',
    ).saveTo('$name.png');
  }

  @override
  Widget build(BuildContext context) => Center(child: Text(_status));
}
