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
import 'package:custom_craft/studio/ui/studio_loader.dart';
import 'package:custom_craft/studio/ui/studio_tools.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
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

/// The studio, where the design that is open in [StudioModel] is turned and
/// decorated.
class StudioScreen extends StatefulWidget implements WidePage {
  const StudioScreen({super.key});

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
      loadCatalog: Catalog.load,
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
    return Scaffold(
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
      body: StudioLoader(
        studio: _studio,
        onFlatEditor: () {
          final product = Product.inStudio(_studio.model.design.productId);
          Navigator.pop(context);
          openFlatEditor(context, product);
        },
        child: Column(
          children: [
            Expanded(
              child: _AboveSheet(
                sheetTop: _studio.sheetTop,
                child: Stack(
                  children: [
                    const Positioned.fill(child: StudioBackdrop()),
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
            ),
            ElementBar(studio: _studio),
            StudioToolBar(studio: _studio),
          ],
        ),
      ),
    );
  }
}

/// Keeps [child] out from under a low sheet.
class _AboveSheet extends StatelessWidget {
  const _AboveSheet({required this.sheetTop, required this.child});

  final ValueNotifier<double?> sheetTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = Navigator.of(context).overlay!.context;
    return LayoutBuilder(
      builder: (_, constraints) => ValueListenableBuilder(
        valueListenable: sheetTop,
        builder: (_, sheetTop, child) {
          final box = context.findRenderObject() as RenderBox?;
          if (sheetTop == null || box == null) return child!;
          final top = box
              .localToGlobal(Offset.zero, ancestor: page.findRenderObject())
              .dy;
          return Padding(
            padding: EdgeInsets.only(
              bottom: math.max(0, top + constraints.maxHeight - sheetTop),
            ),
            child: child,
          );
        },
        child: child,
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
          ListenableBuilder(
            listenable: studio,
            builder: (_, __) => PopupMenuButton<void>(
              tooltip: 'Grid and snapping',
              icon: Icon(studio.isGridOn ? Icons.grid_on : Icons.grid_off),
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  checked: studio.isGridOn,
                  onTap: () => studio.isGridOn = !studio.isGridOn,
                  child: const Text('Show grid (2.5 cm)'),
                ),
                CheckedPopupMenuItem(
                  checked: studio.isSnapping,
                  onTap: () => studio.isSnapping = !studio.isSnapping,
                  child: const Text('Snap while moving'),
                ),
              ],
            ),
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
