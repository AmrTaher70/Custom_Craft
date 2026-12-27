import 'dart:math' as math;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/element_bar.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_tools.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:provider/provider.dart';

/// Opens the editor that draws on pictures of the product.
Future<void> openFlatEditor(BuildContext context, Product product) {
  context.read<DesignModel>().startWith(product);
  return openPage<void>(context, const DesignScreen());
}

/// The studio, where a 3D product is turned and decorated.
class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    required this.productId,
    this.isNew = true,
  });

  final String productId;

  /// False to continue the design that is open in [StudioModel].
  final bool isNew;

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen>
    with SingleTickerProviderStateMixin {
  late final StudioController _studio;
  late final AnimationController _flight;
  StudioCamera _from = const StudioCamera();
  StudioCamera _to = const StudioCamera();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..addListener(_fly);
    final model = context.read<StudioModel>();
    _studio = StudioController(
      model: model,
      renderer: context.read<ProductRenderer Function()>()(),
      loadCatalog: () async {
        final catalog = await Catalog.load();
        if (widget.isNew) model.start(catalog.product(widget.productId));
        return catalog;
      },
    )..load();
    // The right mouse button moves the view.
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
  }

  @override
  void dispose() {
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    _flight.dispose();
    _studio.dispose();
    super.dispose();
  }

  void _fly() => _studio.camera = StudioCamera.lerp(
        _from,
        _to,
        Curves.easeInOutCubic.transform(_flight.value),
      );

  void _flyTo(StudioCamera camera) {
    _from = _studio.camera;
    _to = camera;
    _flight.forward(from: 0);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final saved = context.read<SavedDesignsModel>();
    final model = _studio.model;
    try {
      final picture = await _studio.takePicture();
      if (kIsWeb) {
        // Browsers download the picture as well.
        await XFile.fromData(
          picture,
          name: 'design_image.png',
          mimeType: 'image/png',
        ).saveTo('design_image.png');
      }
      final isStored = await saved.add(
        picture,
        project: model.design,
        photos: model.images,
      );
      if (isStored) model.markSaved();
      if (!mounted) return;
      showMessage(
        context,
        isStored
            ? 'Design saved'
            : 'This design will be gone when you close the app, because it '
                'could not be stored on your device.',
      );
      openPage(context, _picturePage(picture));
    } catch (error) {
      debugPrint('Could not save the design: $error');
      if (mounted) showMessage(context, 'Failed to save design');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _picturePage(Uint8List picture) => Builder(
        builder: (context) => SavedDesignScreen(
          image: picture,
          onEdit: () => Navigator.pop(context),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PageAppBar(
          title: 'Customize',
          leading: AppCloseButton(onPressed: () => Navigator.pop(context)),
          action: ListenableBuilder(
            listenable: _studio,
            builder: (_, __) => AppBarButton(
              label: 'Save',
              onPressed: _isSaving || !_studio.isReady ? null : _save,
            ),
          ),
        ),
        // Only the first load rebuilds this. What changes while turning the
        // product listens for itself.
        body: _WhenLoaded(
          studio: _studio,
          onFlatEditor: () {
            final product = Product.all
                .firstWhere((product) => product.studioId == widget.productId);
            Navigator.pop(context);
            openFlatEditor(context, product);
          },
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    const Positioned.fill(child: _Backdrop()),
                    Positioned.fill(
                      child: Listener(
                        // A touch takes over from a camera move.
                        onPointerDown: (_) => _flight.stop(),
                        child: StudioViewport(studio: _studio),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: _ZoomButtons(studio: _studio, onMove: _flyTo),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 8,
                      child: _ViewButtons(studio: _studio, onMove: _flyTo),
                    ),
                  ],
                ),
              ),
              ElementBar(studio: _studio),
              StudioToolBar(studio: _studio),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows [child] once the product is there.
class _WhenLoaded extends StatelessWidget {
  const _WhenLoaded({
    required this.studio,
    required this.onFlatEditor,
    required this.child,
  });

  final StudioController studio;
  final VoidCallback onFlatEditor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: studio,
      builder: (_, __) {
        if (studio.isReady) return child;
        if (studio.error == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Preparing the 3D studio', style: AppTextStyles.hint),
              ],
            ),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'The 3D studio could not start on this device.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.sectionTitle,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: onFlatEditor,
                  child: const Text('Use the 2D editor'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.2),
          radius: 1.1,
          colors: [Color(0xffF4F6F7), Color(0xffC9D5D9)],
        ),
      ),
    );
  }
}

class _ZoomButtons extends StatelessWidget {
  const _ZoomButtons({required this.studio, required this.onMove});

  final StudioController studio;
  final ValueChanged<StudioCamera> onMove;

  @override
  Widget build(BuildContext context) {
    void zoom(double factor) => onMove(
          studio.camera.copyWith(zoom: studio.camera.zoom * factor),
        );
    return Material(
      color: Colors.white70,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          IconButton(
            tooltip: 'Zoom in',
            icon: const Icon(Icons.add),
            onPressed: () => zoom(1.4),
          ),
          IconButton(
            tooltip: 'Zoom out',
            icon: const Icon(Icons.remove),
            onPressed: () => zoom(1 / 1.4),
          ),
          IconButton(
            tooltip: 'Reset the view',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => onMove(const StudioCamera()),
          ),
        ],
      ),
    );
  }
}

class _ViewButtons extends StatelessWidget {
  const _ViewButtons({required this.studio, required this.onMove});

  final StudioController studio;
  final ValueChanged<StudioCamera> onMove;

  /// Left and right are the wearer's, as in "left sleeve".
  static const _views = [
    ('Front', 0.0),
    ('Left', math.pi / 2),
    ('Back', math.pi),
    ('Right', -math.pi / 2),
  ];

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Material(
        color: Colors.white70,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: ListenableBuilder(
          listenable: studio,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (label, yaw) in _views)
                _button(
                  label,
                  isCurrent: math.cos(studio.camera.yaw - yaw) > 0.92,
                  onTap: () => onMove(
                    studio.camera.copyWith(
                      yaw: yaw,
                      pitch: StudioCamera.defaultPitch,
                      pan: Offset.zero,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(
    String label, {
    required bool isCurrent,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isCurrent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          color: isCurrent ? AppColors.primary : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: isCurrent ? Colors.white : AppColors.icon,
            ),
          ),
        ),
      ),
    );
  }
}
