import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:custom_craft/studio/surface/print_files.dart';

/// The printed areas of a design, worked out from its 3D model.
class PreparedPrint {
  const PreparedPrint(this.files, this.missing, this._garment);

  final PrintFiles files;

  /// The names of photos that are no longer on the device.
  final List<String> missing;
  final Garment _garment;

  /// For a design with a [DesignSubject.document].
  static Future<PreparedPrint> of(DesignSubject design) async {
    final document = design.document!;
    final photos =
        await design.loadPhotos?.call() ?? const <String, Uint8List>{};
    final style =
        Catalog.current.product(document.productId).style(document.style);
    final garment = await Catalog.current.garment(style);
    final isOlder = document.modelVersion != style.modelVersion;
    final missing = <String>[];
    final elements = <DesignElement>[];
    for (final element in document.elements) {
      if (!element.visible) continue;
      if (element.content case ImageContent(:final file)
          when !photos.containsKey(file)) {
        missing.add(element.name);
        continue;
      }
      elements.add(
        isOlder
            ? element.copyWith(anchor: garment.adopt(element.anchor))
            : element,
      );
    }
    final files = await PrintFiles.of(
      document.copyWith(elements: elements),
      garment,
      (file) async => photos[file]!,
    );
    return PreparedPrint(files, missing, garment);
  }

  /// Looks straight at [area], so that it fills much of the view.
  StudioCamera cameraOn(PrintArea area) {
    final normal = area.anchor.normal;
    final yaw = math.atan2(normal.x, normal.z);
    final pitch = math.asin(normal.y.clamp(-1, 1)).clamp(-0.5, 0.6).toDouble();
    final extent = _garment.max - _garment.min;
    final reach = math.max(extent.y, math.max(extent.x, extent.z));
    final off =
        area.anchor.position - (_garment.min + _garment.max).scaled(0.5);
    final right = (math.cos(yaw), -math.sin(yaw));
    final zoom = (reach * 0.55 / area.bounds.longestSide).clamp(1.25, 2.4);
    return const StudioCamera().copyWith(
      yaw: yaw,
      pitch: pitch,
      zoom: zoom,
      pan: Offset(
        -(off.x * right.$1 + off.z * right.$2) / reach,
        (off.y * math.cos(pitch) -
                    (off.x * math.sin(yaw) + off.z * math.cos(yaw)) *
                        math.sin(pitch)) /
                reach -
            // Above the words, as the whole product is.
            0.09 / zoom,
      ),
    );
  }
}
