import 'dart:async';
import 'dart:math' as math;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/design_screen.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/element_bar.dart';
import 'package:custom_craft/studio/ui/export_sheet.dart';
import 'package:custom_craft/studio/ui/history_sheet.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_loader.dart';
import 'package:custom_craft/studio/ui/studio_tools.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Opens the editor that draws on pictures of the product.
Future<void> openFlatEditor(BuildContext context, Product product) {
  context.read<DesignModel>().startWith(product);
  return openPage<void>(context, const DesignScreen());
}

/// The studio, where the design that is open in [StudioModel] is turned and
/// decorated.
///
/// Everything is stored while the user works, so that closing the app loses
/// nothing.
class StudioScreen extends StatefulWidget implements WidePage {
  const StudioScreen({super.key, this.startsWithExport = false});

  /// Opens the export as soon as the design is there.
  final bool startsWithExport;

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

  /// What is done is stored after a moment without changes.
  static const _pause = Duration(milliseconds: 1200);

  /// A new picture takes more work, so it waits for a longer break.
  static const _longPause = Duration(seconds: 6);

  late final StudioModel _model;
  late final SavedDesignsModel _saved;
  late final AppLifecycleListener _lifecycle;
  late NavigatorState _navigator;
  Timer? _timer;
  Timer? _pictureTimer;

  /// Whether the picture in My Designs is older than the design.
  bool _needsPicture = false;
  bool _isWarned = false;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..addListener(_fly);
    _model = context.read<StudioModel>()..isShown = true;
    _saved = context.read<SavedDesignsModel>();
    _needsPicture =
        _model.isSaved && _saved.design(_model.design.id)?.image == null;
    _model.addListener(_changed);
    _studio = StudioController(
      model: _model,
      renderer: context.read<ProductRenderer Function()>()(),
      loadCatalog: Catalog.shared,
    );
    _studio.load().then((_) {
      if (mounted && _studio.isReady && widget.startsWithExport) _export();
    });
    _lifecycle = AppLifecycleListener(onHide: _keep);
    // The right mouse button moves the view.
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navigator = Navigator.of(context);
  }

  @override
  void dispose() {
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    _model
      ..removeListener(_changed)
      ..isShown = false;
    // Listeners must not hear of this while the page is taken down.
    if (_timer?.isActive ?? false) {
      Future(() async {
        if (_navigator.mounted) await _keep();
      });
    }
    _timer?.cancel();
    _pictureTimer?.cancel();
    _lifecycle.dispose();
    _flight.dispose();
    _studio.dispose();
    super.dispose();
  }

  void _changed() {
    if (_model.isSaved) return;
    _needsPicture = true;
    _pictureTimer?.cancel();
    _timer?.cancel();
    _timer = Timer(_pause, _keep);
  }

  Future<bool>? _keeping;

  /// Stores the design as it is now, unless nothing was made yet.
  Future<bool> _keep({Uint8List? picture}) async {
    _timer?.cancel();
    // One after the other, so that an older state never comes last.
    while (_keeping != null) {
      await _keeping;
    }
    final design = _model.design;
    final isKnown = _saved.design(design.id) != null;
    if (picture == null &&
        (_model.isSaved || !_model.hasUnsavedWork && !isKnown)) {
      return true;
    }
    final keeping = _saved.add(
      picture,
      project: design,
      photos: _model.images,
    );
    _keeping = keeping;
    final isStored = await keeping;
    _keeping = null;
    if (isStored) {
      _model.markSaved(design);
      if (picture != null) {
        _needsPicture = !_model.isSaved;
      } else if (mounted) {
        _pictureTimer?.cancel();
        _pictureTimer = Timer(_longPause, _renewPicture);
      }
    } else if (mounted && !_isWarned) {
      _isWarned = true;
      showMessage(
        context,
        'This design will be gone when you close the app, because it could '
        'not be stored on your device.',
      );
    }
    return isStored;
  }

  /// Keeps the picture in My Designs up to date, for when the app is closed
  /// from here.
  Future<void> _renewPicture() async {
    if (_isSaving || !_studio.isReady) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    final design = _model.design;
    try {
      final picture = await _studio.takePicture();
      if (mounted && identical(design, _model.design)) {
        await _keep(picture: picture);
      }
    } catch (error) {
      debugPrint('Could not take a picture: $error');
    }
  }

  /// Goes back, after storing the design with a new picture for My Designs.
  Future<void> _leave() async {
    if (_isSaving) return;
    if (_studio.isReady && _needsPicture && _hasDesign) {
      setState(() => _isSaving = true);
      Uint8List? picture;
      try {
        picture =
            await _studio.takePicture().timeout(const Duration(seconds: 10));
      } catch (error) {
        debugPrint('Could not take a picture: $error');
      }
      await _keep(picture: picture);
    } else {
      await _keep();
    }
    if (mounted) Navigator.pop(context);
  }

  bool get _hasDesign =>
      _model.design.elements.isNotEmpty ||
      _saved.design(_model.design.id) != null;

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

  Future<void> _showHistory() =>
      openLowTool(context, _studio, (_) => HistorySheet(studio: _studio));

  Future<void> _export() {
    // A message would cover the button of the sheet.
    ScaffoldMessenger.of(context).clearSnackBars();
    return openTool<void>(
      context,
      (_) => ExportSheet(
        studio: _studio,
        name: _saved.design(_model.design.id)?.name ?? _studio.product.name,
      ),
    );
  }

  /// Shows the finished design, with what can be done with it.
  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final picture = await _studio.takePicture();
      final isStored = await _keep(picture: picture);
      if (!mounted) return;
      if (isStored) showMessage(context, 'Design saved');
      final wantsExport = await openPage<bool>(context, _picturePage(picture));
      if (mounted && (wantsExport ?? false)) _export();
    } catch (error) {
      debugPrint('Could not save the design: $error');
      if (mounted) showMessage(context, 'Failed to save design');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _picturePage(Uint8List picture) => Builder(
        builder: (context) => SavedDesignScreen(
          design: DesignSubject(
            image: picture,
            product: _studio.product,
            color: _model.design.color,
            name: _saved.design(_model.design.id)?.name ?? _studio.product.name,
            document: _model.design,
            loadPhotos: () async => _model.images,
          ),
          onEdit: () => Navigator.pop(context),
          onExport: () => Navigator.pop(context, true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hasPopped, _) {
        if (!hasPopped) _leave();
      },
      child: CallbackShortcuts(
        bindings: {
          for (final isMac in [false, true]) ...{
            SingleActivator(
              LogicalKeyboardKey.keyZ,
              control: !isMac,
              meta: isMac,
            ): _studio.undo,
            SingleActivator(
              LogicalKeyboardKey.keyZ,
              control: !isMac,
              meta: isMac,
              shift: true,
            ): _studio.redo,
          },
          const SingleActivator(LogicalKeyboardKey.keyY, control: true):
              _studio.redo,
        },
        child: Focus(autofocus: true, child: _page(context)),
      ),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: ListenableBuilder(
          listenable: Listenable.merge([_studio, _model]),
          builder: (_, __) => PageAppBar(
            title: 'Customize',
            note: !_studio.isReady || !_hasDesign
                ? null
                : _model.isSaved
                    ? 'Saved'
                    : 'Saving…',
            leading: AppCloseButton(onPressed: _leave),
            action: AppBarButton(
              label: 'Save',
              onPressed: _isSaving || !_studio.isReady ? null : _save,
            ),
          ),
        ),
      ),
      // Only the first load rebuilds this. What changes while turning the
      // product listens for itself.
      body: StudioLoader(
        studio: _studio,
        onFlatEditor: (product) {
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
                      left: 8,
                      top: 8,
                      child: _HistoryButtons(
                        studio: _studio,
                        onHistory: _showHistory,
                        onExport: _export,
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
                    Positioned(
                      left: 64,
                      right: 64,
                      top: 12,
                      child: _FirstSteps(studio: _studio),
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

/// Tells how to begin, until something is on the product.
class _FirstSteps extends StatelessWidget {
  const _FirstSteps({required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([studio.model, studio.sheetTop]),
        builder: (_, __) => AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: studio.model.design.elements.isEmpty &&
                  studio.sheetTop.value == null
              ? 1
              : 0,
          child: const Text(
            'Drag to turn it. Add text, photos and more with the tools below.',
            textAlign: TextAlign.center,
            style: AppTextStyles.small,
          ),
        ),
      ),
    );
  }
}

class _HistoryButtons extends StatelessWidget {
  const _HistoryButtons({
    required this.studio,
    required this.onHistory,
    required this.onExport,
  });

  final StudioController studio;
  final VoidCallback onHistory;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white70,
      borderRadius: BorderRadius.circular(14),
      child: ListenableBuilder(
        listenable: studio.model,
        builder: (_, __) {
          final history = studio.model.history;
          return Column(
            children: [
              IconButton(
                tooltip: 'Undo',
                icon: const Icon(Icons.undo_rounded),
                onPressed: history.canUndo ? studio.undo : null,
              ),
              IconButton(
                tooltip: 'Redo',
                icon: const Icon(Icons.redo_rounded),
                onPressed: history.canRedo ? studio.redo : null,
              ),
              IconButton(
                tooltip: 'History',
                icon: const Icon(Icons.history_rounded),
                onPressed: onHistory,
              ),
              IconButton(
                tooltip: 'Export pictures',
                icon: const Icon(Icons.file_download_outlined),
                onPressed: onExport,
              ),
            ],
          );
        },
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
              icon: Icon(
                Icons.grid_on,
                color: studio.isGridOn ? AppColors.primary : AppColors.icon,
              ),
              style: IconButton.styleFrom(
                backgroundColor: studio.isGridOn ? AppColors.mint : null,
              ),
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
              for (final ProductSide(:label, :yaw) in studio.product.sides)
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
