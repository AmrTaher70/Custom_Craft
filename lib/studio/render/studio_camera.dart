import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math.dart' show Ray, Vector3;

/// Left and right are the wearer's, as in "left sleeve".
enum ProductSide {
  front('Front', 0),
  left('Left', math.pi / 2),
  back('Back', math.pi),
  right('Right', -math.pi / 2);

  const ProductSide(this.label, this.yaw);

  final String label;

  /// The [StudioCamera.yaw] that looks at it.
  final double yaw;
}

/// A camera that circles the product.
class StudioCamera {
  const StudioCamera({
    this.yaw = 0,
    this.pitch = defaultPitch,
    this.zoom = 1,
    this.pan = Offset.zero,
  });

  static const fieldOfView = 0.5; // Radians. Narrow, so products look straight.
  static const defaultPitch = 0.08;
  static const _maxPitch = 1.35;
  static const minZoom = 0.6;
  static const maxZoom = 6.0;

  /// How far the camera has gone round to the wearer's left, in radians. Zero
  /// looks at the front.
  final double yaw;
  final double pitch;

  /// Where a product is seen from first. It turns to the front from here.
  static const entrance = StudioCamera(yaw: -0.9);

  /// At 1 the whole product fits in the view.
  final double zoom;

  /// How far the view is moved, in parts of the product's size.
  final Offset pan;

  StudioCamera copyWith({
    double? yaw,
    double? pitch,
    double? zoom,
    Offset? pan,
  }) =>
      StudioCamera(
        yaw: yaw ?? this.yaw,
        pitch: (pitch ?? this.pitch).clamp(-_maxPitch, _maxPitch),
        zoom: (zoom ?? this.zoom).clamp(minZoom, maxZoom),
        pan: Offset(
          (pan ?? this.pan).dx.clamp(-0.6, 0.6),
          (pan ?? this.pan).dy.clamp(-0.6, 0.6),
        ),
      );

  static StudioCamera lerp(StudioCamera a, StudioCamera b, double t) {
    // The short way round.
    final turn = (b.yaw - a.yaw + math.pi) % (2 * math.pi) - math.pi;
    return StudioCamera(
      yaw: a.yaw + turn * t,
      pitch: lerpDouble(a.pitch, b.pitch, t)!,
      zoom: math.exp(lerpDouble(math.log(a.zoom), math.log(b.zoom), t)!),
      pan: Offset.lerp(a.pan, b.pan, t)!,
    );
  }
}

/// A [StudioCamera] looking at a product of a known size through a view of a
/// known size.
class StudioView {
  StudioView(this.camera, this.size, Vector3 min, Vector3 max) {
    final extent = max - min;
    final across = math.max(extent.x, extent.z);
    final reach = math.max(extent.y, across);
    final half = math.tan(StudioCamera.fieldOfView / 2);
    final aspect = size.isEmpty ? 1.0 : size.width / size.height;
    // How much closer the product comes. The sides of a narrow one do so while it
    // turns, and would leave the view.
    final depth =
        extent.y > across ? across * 0.8 : math.min(extent.x, extent.z);
    final fit =
        math.max(extent.y, across / aspect) / 2 * 1.06 / half + depth / 2;
    distance = fit / camera.zoom;

    backward = Vector3(
      math.sin(camera.yaw) * math.cos(camera.pitch),
      math.sin(camera.pitch),
      math.cos(camera.yaw) * math.cos(camera.pitch),
    );
    right = Vector3(math.cos(camera.yaw), 0, -math.sin(camera.yaw));
    up = backward.cross(right);
    target = (min + max) * 0.5 +
        right * (-camera.pan.dx * reach) +
        up * (camera.pan.dy * reach);
    position = target + backward * distance;
    _scale = size.height / 2 / half;
    _reach = reach;
  }

  final StudioCamera camera;
  final Size size;
  late final double distance;
  late final Vector3 position;
  late final Vector3 target;
  late final Vector3 right;
  late final Vector3 up;
  late final Vector3 backward;
  late final double _scale;
  late final double _reach;

  /// Where [point] appears in the view, or null when it is behind the camera.
  Offset? project(Vector3 point) {
    final d = point - position;
    final depth = -d.dot(backward);
    if (depth <= 0.01) return null;
    return Offset(
      size.width / 2 + d.dot(right) / depth * _scale,
      size.height / 2 - d.dot(up) / depth * _scale,
    );
  }

  /// The line of sight through [point] of the view.
  Ray rayThrough(Offset point) {
    final direction = right * ((point.dx - size.width / 2) / _scale) +
        up * ((size.height / 2 - point.dy) / _scale) -
        backward;
    return Ray.originDirection(position, direction..normalize());
  }

  Ray rayTo(Vector3 point) =>
      Ray.originDirection(position, (point - position)..normalize());

  /// The [StudioCamera.pan] that moves the product by [pixels] on the screen.
  Offset panBy(Offset pixels) =>
      camera.pan + pixels * (distance / _scale / _reach);
}
