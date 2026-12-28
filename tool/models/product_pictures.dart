// Makes the pictures of the 3D products for the lists in the app.
//
//   flutter build web --no-web-resources-cdn -t tool/models/product_pictures.dart
//
// Serve build/web and open it, with ?product=bag at the end of the address for one
// product: the browser downloads the PNG files. Then put them in the app with
//
//   python tool/models/save_pictures.py <folder with the PNG files>
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/scene_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show XFile;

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
    final catalog = await Catalog.shared();
    final json = jsonDecode(await rootBundle.loadString(Catalog.path)) as Map;
    final colors = {
      for (final item in (json['products'] as List).cast<Map>())
        item['id']: item['pictureColor'] as String?,
    };
    final wanted = Uri.base.queryParameters['product'];
    for (final product in catalog.products) {
      if (wanted != null && wanted != product.id) continue;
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
        final color = colors[product.id];
        if (color != null) model.setColor(colorFromHex(color));
        await studio.settled;
        await _save(studio, const StudioCamera(yaw: 0.35), name);
        if (style == product.styles.first) {
          // For the 2D editor, if there are no better photos.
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
