import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/features/design/design_canvas.dart';
import 'package:custom_craft/features/design/layer_strip.dart';
import 'package:custom_craft/features/design/tool_bar.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/widgets/app_background.dart';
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
      final isStored = await savedDesigns.add(picture);
      if (!mounted) return;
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
          image: picture,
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

  @override
  Widget build(BuildContext context) {
    final design = context.watch<DesignModel>();
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PageAppBar(
          title: 'Customize',
          leading: AppCloseButton(onPressed: () => Navigator.pop(context)),
          action: AppBarButton(
            label: 'Save',
            onPressed: _isSaving ? null : _save,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: const Color(0xffEFEFEF),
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
        for (final (index, picture) in design.product.sides.indexed)
          Semantics(
            button: true,
            selected: index == side,
            label: index == 0 ? 'Front' : 'Back',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(index),
              child: SizedBox.square(
                dimension: 88,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 200),
                  scale: index == side ? 0.95 : 0.65,
                  child: TintedPicture(
                    picture,
                    color: design.productColor,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
