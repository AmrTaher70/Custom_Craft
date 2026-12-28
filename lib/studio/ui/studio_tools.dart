import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/features/design/tools/picture_tool.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/product_options.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/tool_buttons.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const _textWidth = 0.2;
const _photoWidth = 0.2;
const _shapeWidth = 0.14;
const _iconWidth = 0.1;

/// The buttons that open the studio's tools.
class StudioToolBar extends StatelessWidget {
  const StudioToolBar({super.key, required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final tools = <(String, IconData, VoidCallback)>[
      ('Product', Icons.checkroom_rounded, () => _openProduct(context)),
      ('AI', Icons.auto_fix_high_outlined, () => _addAiImage(context)),
      ('Text', Icons.text_fields_outlined, () => _addText(context)),
      ('Color', Icons.color_lens_outlined, () => _openColors(context)),
      ('Shapes', Icons.circle_outlined, () => _addPicture(context, 'shape')),
      (
        'Icons',
        Icons.insert_emoticon_outlined,
        () => _addPicture(context, 'icon'),
      ),
      ('Photos', Icons.photo_outlined, () => _addPhoto(context)),
    ];
    return ToolButtons(tools: tools);
  }

  Future<void> _addText(BuildContext context) => _openSheet(
        context,
        (sheet) => TextEditor(
          color: readableOn(studio.model.design.color),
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

  Future<void> _addPicture(BuildContext context, String type) => _openSheet(
        context,
        (sheet) => _PictureChooser(
          type: type,
          color: readableOn(studio.model.design.color),
          onDone: (content) => _add(
            context,
            content,
            type == 'icon' ? _iconWidth : _shapeWidth,
          ),
        ),
      );

  Future<void> _addAiImage(BuildContext context) => _openSheet(
        context,
        (sheet) => AiTool(
          onImage: (bytes) =>
              _add(context, studio.model.addImage(bytes), _photoWidth),
        ),
      );

  Future<void> _addPhoto(BuildContext context) async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final content = studio.model.addImage(await file.readAsBytes());
      // Finds out now whether this is a picture that can be shown.
      await studio.pictures.pictureOf(content);
      if (context.mounted) _add(context, content, _photoWidth);
    } catch (error) {
      debugPrint('Could not open the photo: $error');
      if (context.mounted) showMessage(context, 'Could not open the photo');
    }
  }

  void _add(BuildContext context, ElementContent content, double width) {
    if (!context.mounted) return;
    studio.model.add(content, studio.anchorForNew(width), width);
  }

  Future<void> _openColors(BuildContext context) => _openSheet(
        context,
        (_) => _ColorSheet(studio: studio),
        height: 0.4,
      );

  Future<void> _openProduct(BuildContext context) => _openSheet(
        context,
        (_) => _ProductSheet(studio: studio),
        height: 0.46,
      );
}

/// Changes what [element] shows. It stays where it is.
Future<void> editElement(
  BuildContext context,
  StudioController studio,
  DesignElement element,
) async {
  Future<void> replace(ElementContent content) async {
    final width =
        await studio.pictures.widthFor(content, element.content, element.width);
    studio.model.update(
      element.copyWith(
        content: content,
        name: StudioModel.nameOf(content),
        width: width,
      ),
    );
  }

  switch (element.content) {
    case final TextContent old:
      await _openSheet(
        context,
        (_) => TextEditor(
          text: old.text,
          color: old.color,
          align: old.align,
          font: old.font,
          onDone: ({
            required text,
            required color,
            required align,
            required font,
          }) {
            final value = text.trim();
            if (value.isEmpty) {
              studio.model.remove(element);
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
    case final PictureContent old:
      await _openSheet(
        context,
        (_) => _PictureChooser(
          type: old.type,
          asset: old.asset,
          color: old.color,
          onDone: replace,
        ),
      );
    case ImageContent():
      break;
  }
}

Future<void> _openSheet(
  BuildContext context,
  WidgetBuilder builder, {
  double height = 0.8,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.page,
      // Low sheets change the product behind them, so keep that visible.
      barrierColor: height < 0.5 ? Colors.transparent : null,
      builder: (context) =>
          FractionallySizedBox(heightFactor: height, child: builder(context)),
    );

/// Picks a shape or an icon and its colour.
class _PictureChooser extends StatefulWidget {
  const _PictureChooser({
    required this.type,
    required this.color,
    required this.onDone,
    this.asset,
  });

  final String type;
  final String? asset;
  final Color color;
  final ValueChanged<PictureContent> onDone;

  @override
  State<_PictureChooser> createState() => _PictureChooserState();
}

class _PictureChooserState extends State<_PictureChooser> {
  late String? _asset = widget.asset;
  late Color _color = widget.color;

  @override
  Widget build(BuildContext context) {
    final isShape = widget.type == 'shape';
    return PictureTool(
      title: isShape ? 'Shapes' : 'Icons',
      colorLabel: isShape ? 'Shape Color' : 'Icon Color',
      pictures: isShape ? AssetsData.shapes : AssetsData.icons,
      selected: _asset,
      color: _color,
      onSelected: (asset) => setState(() => _asset = asset),
      onColorChanged: (color) => setState(() => _color = color),
      onDone: () {
        final asset = _asset;
        if (asset == null) return;
        widget.onDone(
          PictureContent(type: widget.type, asset: asset, color: _color),
        );
      },
    );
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
