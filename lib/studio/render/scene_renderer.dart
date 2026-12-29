import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/catalog/catalog_files.dart';
import 'package:custom_craft/studio/render/moving_pace.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' hide Matrix4;
import 'package:flutter/widgets.dart' hide Matrix4;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart'
    show Matrix3, Matrix4, Vector2, Vector3;

final _studioFeatures = SceneFeatures.define(const {SceneFeature.shadows});

/// Draws [garment] once out of sight. That fetches and compiles everything that
/// products share, which takes most of the time that the first one needs.
Future<void> warmUpEngine(Garment garment, List<Fabric> fabrics) async {
  final renderer = SceneRenderer();
  try {
    await renderer.load(garment);
    for (final fabric in fabrics) {
      await renderer.setFabric(fabric, fabrics.last, const Color(0xffffffff));
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xffffffff), BlendMode.src);
    final recording = recorder.endRecording();
    final print = await recording.toImage(16, 16);
    recording.dispose();
    await renderer.setPrint(print, isFinal: true);
    print.dispose();
  } finally {
    renderer.dispose();
  }
}

/// Draws products with flutter_scene: WebGL 2 in browsers, Flutter GPU on phones.
///
/// The colour that somebody picks has to be the colour of the product. So the
/// lights add up to 1 on cloth that faces the camera, nothing bends the colours
/// afterwards, and the cloth hardly shines, because that makes dark colours grey.
class SceneRenderer implements ProductRenderer {
  final _scene = Scene();
  final _view = SceneViewController();
  final _camera = ValueNotifier(const StudioCamera());
  final _shown = ValueNotifier<Garment?>(null);
  final _light = DirectionalLight(
    intensity: 1.55,
    castsShadow: true,
    shadowCascadeCount: 1,
    shadowMaxDistance: 6,
    shadowSoftness: 0.012,
    shadowNormalBias: 0.004,
    shadowDepthBias: 0.004,
    shadowMapResolution: 1024,
  );
  late Garment _garment;

  /// A product that waits for its print.
  (Garment, List<Node>)? _next;

  /// More pixels than this cost a lot of time and are hardly seen.
  static const _sharpest = 2.0;

  final _pace = MovingPace();

  /// Whether the engine has compiled what it needs to draw a product.
  bool _isWarm = false;

  static const _quickSampling = TextureSampling(mipmaps: false);

  /// The colour of the cloth and everything printed on it.
  final _print = LiveTexture();

  late final _materials = {
    for (final name in ['fabric', 'rib'])
      name: PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..baseColorTexture = _print,
    for (final name in ['inside', 'cord'])
      name: PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..specular = 0.1,
    'zip': PhysicallyBasedMaterial()
      ..metallicFactor = 0.6
      ..roughnessFactor = 0.35
      ..setBaseColor(const Color(0xffC3C7CA).toRgba()),
  };

  /// The threads of each fabric, which all products share.
  static final Map<String, Texture2D> _textures = {};

  @override
  Future<void> load(Garment garment) async {
    await Scene.initializeStaticResources();
    if (_shown.value == null) _garment = garment;
    _scene
      ..features = _studioFeatures
      ..directionalLight = _light
      ..environmentIntensity = 1.08
      ..toneMapping = ToneMappingMode.linear;
    final parts = [
      for (final part in garment.parts)
        Node(
          name: part.name,
          mesh: Mesh(
            MeshGeometry.fromArrays(
              positions: part.positions,
              normals: part.normals,
              texCoords: part.texCoords,
              tangents: part.tangents,
              indices: part.indices,
              retainCpuData: false,
            ),
            _materials[part.material]!,
          ),
        ),
    ];
    _next = (garment, parts);
    _lightFor(_camera.value);
  }

  @override
  Future<void> setPrint(ui.Image print, {required bool isFinal}) async {
    // The smaller copies that keep a print calm at a distance take time to
    // make, so a print that is still moving goes without them.
    final sampling = isFinal ? const TextureSampling() : _quickSampling;
    // The first picture of a product says little about the pace of the rest.
    if (!isFinal && _next == null) _pace.moved();
    if (_print.sampling != sampling) _print.sampling = sampling;
    await _print.update(print, opaque: true);
    if (_next case (final garment, final parts)?) {
      _scene
        ..removeAll()
        ..addAll(parts);
      // On something as small as a phone cover, shadows only leave stripes.
      _light.castsShadow = garment.min.distanceTo(garment.max) > 0.25;
      _next = null;
      if (!_isWarm) {
        _isWarm = true;
        // Otherwise the first frame waits for it, and the page stands still.
        // Browsers compile everything at once in the background. Phones do it
        // piece by piece, with room for other frames in between.
        await _scene.warmUp(
          [RenderView(camera: _cameraFor(_camera.value, const Size(1, 1)))],
          sliceBudget: kIsWeb ? null : const Duration(milliseconds: 8),
        );
      }
      _shown.value = _garment = garment;
    }
    _view.requestFrame();
  }

  @override
  Future<void> setFabric(Fabric fabric, Fabric rib, Color color) async {
    final cloth = _next?.$1 ?? _garment;
    for (final (material, look) in [
      (_materials['fabric']!, fabric),
      (_materials['rib']!, rib),
    ]) {
      final texture = await _normalMap(look);
      material
        ..normalTexture = texture
        ..normalTextureTransform = TextureTransform(
          scale: Vector2.all(cloth.textureMetres / look.tileMetres),
        )
        ..normalScale = look.bump
        ..specular = look.shine
        ..roughnessFactor = look.roughness;
    }
    _materials['inside']!
      ..roughnessFactor = 1
      ..setBaseColor(
          Color.lerp(color, const Color(0xff000000), 0.12)!.toRgba());
    _materials['cord']!
      ..roughnessFactor = 0.9
      ..setBaseColor(
          Color.lerp(color, const Color(0xffffffff), 0.25)!.toRgba());
    _view.requestFrame();
  }

  static Future<Texture2D> _normalMap(Fabric fabric) async {
    final loaded = _textures[fabric.normalMap];
    if (loaded != null) return loaded;
    final image = await CatalogFiles.shared.loadImage(fabric.normalMap);
    final texture = await Texture2D.fromImage(
      image,
      content: TextureContent.normal,
      opaque: true,
    );
    image.dispose();
    return _textures[fabric.normalMap] ??= texture;
  }

  /// The lights turn with the camera, as if the product turned in front of them.
  void _lightFor(StudioCamera camera) {
    final turn = Matrix3.rotationY(camera.yaw);
    _light.direction = turn.transformed(Vector3(-0.55, -0.75, -0.75));
    _scene.environmentTransform = turn;
  }

  @override
  void setCamera(StudioCamera camera) {
    _lightFor(camera);
    _pace.moved();
    _camera.value = camera;
  }

  PerspectiveCamera _cameraFor(StudioCamera camera, Size size) {
    final view = StudioView(camera, size, _garment.min, _garment.max);
    return PerspectiveCamera(
      fovRadiansY: StudioCamera.fieldOfView,
      position: view.position,
      target: view.target,
      up: view.up,
      fovNear: 0.05,
      fovFar: 20,
    );
  }

  /// Larger pictures are drawn in pieces of at most this size, because a phone
  /// may not have the graphics memory for one piece.
  static const _pieceSize = 2048.0;

  @override
  Future<ui.Image> capture(StudioCamera camera, Size size) async {
    _lightFor(camera);
    // While the graphics chip is busy, the engine shows the frame before again.
    // That is fine on the screen, but here it would be the wrong picture.
    final framesInFlight = _scene.maxGpuFramesInFlight;
    _scene.maxGpuFramesInFlight = 0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final columns = (size.width / _pieceSize).ceil();
    final rows = (size.height / _pieceSize).ceil();
    // Whole pixels, so that no seam shows between two pieces.
    int cut(double length, int i, int count) => (length * i / count).round();
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final piece = Rect.fromLTRB(
          cut(size.width, column, columns).toDouble(),
          cut(size.height, row, rows).toDouble(),
          cut(size.width, column + 1, columns).toDouble(),
          cut(size.height, row + 1, rows).toDouble(),
        );
        _scene.render(
          rows * columns == 1
              ? _cameraFor(camera, size)
              : _PieceCamera(_cameraFor(camera, size), size, piece),
          canvas,
          viewport: piece,
          pixelRatio: 1,
        );
      }
    }
    _scene.maxGpuFramesInFlight = framesInFlight;
    final recording = recorder.endRecording();
    final image =
        await recording.toImage(size.width.round(), size.height.round());
    recording.dispose();
    _lightFor(_camera.value);
    _view.requestFrame();
    return image;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, constraints) => ListenableBuilder(
          listenable: Listenable.merge([_camera, _shown, _pace]),
          builder: (_, __) => SceneView(
            _scene,
            camera: _cameraFor(_camera.value, constraints.biggest),
            controller: _view,
            renderMode: SceneRenderMode.onDemand,
            pixelRatio: _pace.scale *
                math.min(MediaQuery.devicePixelRatioOf(context), _sharpest),
          ),
        ),
      );

  @override
  void dispose() {
    _camera.dispose();
    _shown.dispose();
    _pace.dispose();
    _scene.dispose();
    _print.dispose();
  }
}

/// Sees only [piece] of what [whole] sees in a view of [size].
class _PieceCamera extends Camera {
  _PieceCamera(this.whole, this.size, this.piece);

  final PerspectiveCamera whole;
  final Size size;
  final Rect piece;

  @override
  Vector3 get position => whole.position;

  @override
  Vector3 get forward => whole.forward;

  @override
  Vector3 get up => whole.up;

  @override
  Matrix4 getViewMatrix() => whole.getViewMatrix();

  @override
  late final CameraProjection projection = () {
    final scale = math.tan(whole.fovRadiansY / 2) / (size.height / 2);
    return OffAxisProjection(
      tanLeft: (piece.left - size.width / 2) * scale,
      tanRight: (piece.right - size.width / 2) * scale,
      tanDown: (size.height / 2 - piece.bottom) * scale,
      tanUp: (size.height / 2 - piece.top) * scale,
      near: whole.fovNear,
      far: whole.fovFar,
    );
  }();
}
