import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/surface/photo_import.dart';
import 'package:custom_craft/studio/ui/draw_sheet.dart';
import 'package:custom_craft/studio/ui/library_sheet.dart';
import 'package:custom_craft/studio/ui/product_options.dart';
import 'package:custom_craft/studio/ui/qr_sheet.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/tool_sheet.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/tool_buttons.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const _textWidth = 0.2;
const _photoWidth = 0.2;
const _shapeWidth = 0.14;
const _iconWidth = 0.1;
const _qrWidth = 0.09;

/// How much of the product the page for drawings covers.
const _pageWidth = 0.24;

/// The buttons that open the studio's tools.
class StudioToolBar extends StatelessWidget {
  const StudioToolBar({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final tools = <(String, IconData, VoidCallback)>[
      ('Product', Icons.checkroom_rounded, () => _openProduct(context)),
      ('Text', Icons.text_fields_outlined, () => _addText(context)),
      ('Photos', Icons.photo_outlined, () => _addPhoto(context)),
      ('Library', Icons.category_outlined, () => _addPicture(context)),
      ('Draw', Icons.draw_outlined, () => _addDrawing(context)),
      ('QR', Icons.qr_code_2, () => _addQr(context)),
      ('Color', Icons.color_lens_outlined, () => _openColors(context)),
      ('AI', Icons.auto_fix_high_outlined, () => _addAiImage(context)),
    ];
    return ToolButtons(tools: tools);
  }

  Future<void> _addText(BuildContext context) => openTool(
        context,
        (_) => TextEditor(
          color: readableOn(studio.model.design.color),
          background: studio.model.design.color,
          onDone: ({
            required text,
            required color,
            required align,
            required font,
          }) {
            final value = text.trim();
            if (value.isEmpty) return;
            _add(
              context,
              TextContent(text: value, font: font, color: color, align: align),
              _textWidth,
            );
          },
        ),
      );

  Future<void> _addPicture(BuildContext context) => openTool(
        context,
        (_) => LibrarySheet(
          color: readableOn(studio.model.design.color),
          background: studio.model.design.color,
          onDone: (content) => _add(
            context,
            content,
            content.type == 'icon' ? _iconWidth : _shapeWidth,
          ),
        ),
      );

  Future<void> _addDrawing(BuildContext context) => openTool(
        context,
        (_) => DrawSheet(
          color: readableOn(studio.model.design.color),
          background: studio.model.design.color,
          pageWidth: _pageWidth * studio.product.printScale,
          onDone: (content, width, _) =>
              studio.model.add(content, studio.anchorForNew(width), width),
        ),
      );

  Future<void> _addQr(BuildContext context) => openTool(
        context,
        (_) => QrSheet(
          cloth: studio.model.design.color,
          onDone: (content) => _add(context, content, _qrWidth),
        ),
      );

  Future<void> _addAiImage(BuildContext context) => openTool(
        context,
        (_) => AiTool(
          onImage: (bytes) =>
              _add(context, studio.model.addImage(bytes), _photoWidth),
        ),
      );

  Future<void> _addPhoto(BuildContext context) async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final content =
          studio.model.addImage(await importPhoto(await file.readAsBytes()));
      // Finds out now whether this is a picture that can be shown.
      await studio.pictures.sourceOf(content);
      if (context.mounted) _add(context, content, _photoWidth);
    } catch (error) {
      debugPrint('Could not open the photo: $error');
      if (context.mounted) showMessage(context, 'Could not open the photo');
    }
  }

  void _add(BuildContext context, ElementContent content, double width) {
    if (!context.mounted) return;
    width *= studio.product.printScale;
    studio.model.add(content, studio.anchorForNew(width), width);
  }

  Future<void> _openColors(BuildContext context) =>
      openLowTool(context, studio, (_) => _ColorSheet(studio: studio));

  Future<void> _openProduct(BuildContext context) =>
      openLowTool(context, studio, (_) => _ProductSheet(studio: studio));
}

/// Changes what [element] shows. It stays where it is.
Future<void> editElement(
  BuildContext context,
  StudioController studio,
  DesignElement element,
) async {
  final old = element.content;
  // A name that the user chose stays.
  final isNamed = element.name != StudioModel.nameOf(old);
  Future<void> replace(
    ElementContent content, {
    double? width,
    Anchor? anchor,
  }) async {
    width ??= await studio.pictures.widthFor(content, old, element.width);
    studio.model.update(
      element.copyWith(
        content: content,
        name: isNamed ? null : StudioModel.nameOf(content),
        width: width,
        anchor: anchor,
      ),
    );
  }

  switch (old) {
    case TextContent():
      await openTool<void>(
        context,
        (_) => TextEditor(
          text: old.text,
          color: old.color,
          align: old.align,
          font: old.font,
          background: studio.model.design.color,
          onDone: ({
            required text,
            required color,
            required align,
            required font,
          }) {
            final value = text.trim();
            if (value.isEmpty) {
              studio.model.removeAll([element]);
            } else {
              replace(
                TextContent(
                  text: value,
                  font: font,
                  color: color,
                  align: align,
                ),
              );
            }
          },
        ),
      );
    case PictureContent():
      await openTool<void>(
        context,
        (_) => LibrarySheet(
          current: old,
          color: old.color,
          background: studio.model.design.color,
          onDone: replace,
        ),
      );
    case DrawingContent():
      await openTool<void>(
        context,
        (_) => DrawSheet(
          current: old,
          currentWidth: element.width,
          pageWidth: _pageWidth * studio.product.printScale,
          color: old.strokes.last.color,
          background: studio.model.design.color,
          onDone: (content, width, middle) {
            // What was there before stays in its place.
            final (right, up) = element.anchor.axes;
            replace(
              content,
              width: width,
              anchor: studio.garment.nearest(
                element.anchor,
                right * middle.dx - up * middle.dy,
              ),
            );
          },
        ),
      );
    case QrContent():
      await openTool<void>(
        context,
        (_) => QrSheet(
          current: old,
          cloth: studio.model.design.color,
          onDone: replace,
        ),
      );
    case ImageContent():
      break;
  }
}

class _ColorSheet extends StatelessWidget {
  const _ColorSheet({required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Color', onDone: () => Navigator.pop(context)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gaps.l, 0, Gaps.l, Gaps.m),
        child: ColorOptions(studio: studio),
      ),
    );
  }
}

/// The product itself, which can change at any time. The design stays.
class _ProductSheet extends StatelessWidget {
  const _ProductSheet({required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(
        title: studio.product.name,
        onDone: () => Navigator.pop(context),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gaps.l, 0, Gaps.l, Gaps.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StyleOptions(studio: studio),
            FabricOptions(studio: studio),
            SizeOptions(studio: studio),
          ],
        ),
      ),
    );
  }
}
