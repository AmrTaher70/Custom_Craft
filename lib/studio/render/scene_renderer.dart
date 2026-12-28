import 'dart:ui' as ui;

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/garment.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' show Matrix3, Vector2, Vector3;

final _studioFeatures = SceneFeatures.define(const {SceneFeature.shadows});

/// Draws products with flutter_scene: WebGL 2 in browsers, Flutter GPU on phones.
class SceneRenderer implements ProductRenderer {
  final _scene = Scene();
  final _view = SceneViewController();
  final _camera = ValueNotifier(const StudioCamera());
  final _shown = ValueNotifier<Garment?>(null);
  final _light = DirectionalLight(
    intensity: 2.2,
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

  static const _quickSampling = TextureSampling(mipmaps: false);

  /// The colour of the cloth and everything printed on it.
  final _print = LiveTexture();

  late final _materials = {
    for (final name in ['fabric', 'rib'])
      name: PhysicallyBasedMaterial()
        ..metallicFactor = 0
        ..baseColorTexture = _print,
    for (final name in ['inside', 'cord'])
      name: PhysicallyBasedMaterial()..metallicFactor = 0,
    'zip': PhysicallyBasedMaterial()
      ..metallicFactor = 0.6
      ..roughnessFactor = 0.35
      ..setBaseColor(const Color(0xffC3C7CA).toRgba()),
  };
  final Map<String, Texture2D> _textures = {};

  @override
  Future<void> load(Garment garment) async {
    await Scene.initializeStaticResources();
    if (_shown.value == null) _garment = garment;
    _scene
      ..features = _studioFeatures
      ..directionalLight = _light
      ..environmentIntensity = 0.85;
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
    if (_print.sampling != sampling) _print.sampling = sampling;
    await _print.update(print, opaque: true);
    if (_next case (final garment, final parts)?) {
      _scene
        ..removeAll()
        ..addAll(parts);
      _next = null;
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

  Future<Texture2D> _normalMap(Fabric fabric) async {
    final loaded = _textures[fabric.id];
    if (loaded != null) return loaded;
    final data = await rootBundle.load(fabric.normalMap);
    final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final texture = await Texture2D.fromImage(
      image,
      content: TextureContent.normal,
      opaque: true,
    );
    image.dispose();
    return _textures[fabric.id] = texture;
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

  @override
  Future<ui.Image> capture(StudioCamera camera, Size size) async {
    _lightFor(camera);
    final recorder = ui.PictureRecorder();
    _scene.render(
      _cameraFor(camera, size),
      Canvas(recorder),
      viewport: Offset.zero & size,
      pixelRatio: 1,
    );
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
          listenable: Listenable.merge([_camera, _shown]),
          builder: (_, __) => SceneView(
            _scene,
            camera: _cameraFor(_camera.value, constraints.biggest),
            controller: _view,
            renderMode: SceneRenderMode.onDemand,
          ),
        ),
      );

  @override
  void dispose() {
    _camera.dispose();
    _shown.dispose();
    _scene.dispose();
    _print.dispose();
  }
}
