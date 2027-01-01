import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/design_canvas.dart';
import 'package:custom_craft/features/design/layer_strip.dart';
import 'package:custom_craft/features/design/tool_bar.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:provider/provider.dart';

/// The editor where a product is decorated.
class DesignScreen extends StatefulWidget {
  const DesignScreen({super.key});

  @override
  State<DesignScreen> createState() => _DesignScreenState();
}

class _DesignScreenState extends State<DesignScreen> {
  /// Saved pictures are three times the canvas size, sharp enough to share.
  static const _exportScale = 3.0;

  final _canvasKey = GlobalKey();
  int _side = 0;
  bool _isSaving = false;

  Future<Uint8List> _capture() async {
    final canvas =
        _canvasKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await canvas.toImage(pixelRatio: _exportScale);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final savedDesigns = context.read<SavedDesignsModel>();
    final design = context.read<DesignModel>();
    try {
      final picture = await _capture();
      if (kIsWeb) {
        // Browsers download the picture as well.
        await XFile.fromData(
          picture,
          name: 'design_image.png',
          mimeType: 'image/png',
        ).saveTo('design_image.png');
      }
      final isStored =
          await savedDesigns.add(picture, name: design.product.name);
      if (!mounted) return;
      if (isStored) design.markSaved();
      showMessage(
        context,
        isStored
            ? 'Design saved'
            : 'This design will be gone when you close the app, because it '
                'could not be stored on your device.',
      );
      openPage(
        context,
        SavedDesignScreen(
          design: DesignSubject(
            image: picture,
            product: design.product,
            color: design.productColor,
          ),
          onEdit: () => Navigator.pop(context),
        ),
      );
    } catch (error) {
      debugPrint('Could not save the design: $error');
      if (mounted) showMessage(context, 'Failed to save design');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Goes back. Work that is not saved is only lost when the user says so.
  Future<void> _leave() async {
    if (context.read<DesignModel>().hasUnsavedWork) {
      final wantsToLeave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Leave without saving?'),
          content: const Text(
            'This design is lost when you close the app or start with another '
            'product.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Leave'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
          ],
        ),
      );
      if (!(wantsToLeave ?? false)) return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hasPopped, _) {
        if (!hasPopped) _leave();
      },
      child: _page(context.watch<DesignModel>()),
    );
  }

  Widget _page(DesignModel design) {
    return Scaffold(
      appBar: PageAppBar(
        title: 'Customize',
        leading: AppCloseButton(onPressed: _leave),
        action: AppBarButton(
          label: 'Save',
          onPressed: _isSaving ? null : _save,
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ColoredBox(
              color: AppColors.stage,
              child: Column(
                children: [
                  Expanded(
                    child: FittedBox(
                      child: DesignCanvas(
                        boundaryKey: _canvasKey,
                        design: design,
                        side: _side,
                      ),
                    ),
                  ),
                  _SidePicker(
                    design: design,
                    side: _side,
                    onChanged: (side) => setState(() => _side = side),
                  ),
                ],
              ),
            ),
          ),
          LayerStrip(design: design),
          const DesignToolBar(),
        ],
      ),
    );
  }
}

/// Switches between the front and the back of the product.
class _SidePicker extends StatelessWidget {
  const _SidePicker({
    required this.design,
    required this.side,
    required this.onChanged,
  });

  final DesignModel design;
  final int side;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (index, (picture, grey))
            in design.product.photos!.sides.indexed)
          Semantics(
            button: true,
            selected: index == side,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(index),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Column(
                  children: [
                    SizedBox.square(
                      dimension: 60,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 200),
                        scale: index == side ? 1 : 0.7,
                        child: TintedPicture(
                          picture,
                          grey: grey,
                          color: design.productColor,
                        ),
                      ),
                    ),
                    Text(
                      index == 0 ? 'Front' : 'Back',
                      style: AppTextStyles.small.copyWith(
                        color: index == side ? AppColors.primary : null,
                        fontWeight: index == side ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
