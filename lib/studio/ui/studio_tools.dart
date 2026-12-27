import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/ai_tool.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/features/design/tools/picture_tool.dart';
import 'package:custom_craft/features/design/tools/text_tool.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/widgets/app_bars.dart';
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
      ('AI', Icons.auto_fix_high_outlined, () => _addAiImage(context)),
      ('Text', Icons.text_fields_outlined, () => _addText(context)),
      ('Color', Icons.color_lens_outlined, () => _openColors(context)),
      ('Fabric', Icons.texture, () => _openFabrics(context)),
      ('Shapes', Icons.circle_outlined, () => _addPicture(context, 'shape')),
      (
        'Icons',
        Icons.insert_emoticon_outlined,
        () => _addPicture(context, 'icon'),
      ),
      ('Photos', Icons.photo_outlined, () => _addPhoto(context)),
    ];
    return Container(
      height: 76,
      margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(top: BorderSide(color: Colors.white)),
      ),
      child: Row(
        children: [
          for (final (label, icon, onTap) in tools)
            Expanded(
              child: InkResponse(
                onTap: onTap,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 26),
                    const SizedBox(height: 6),
                    FittedBox(
                      child: Text(label, style: const TextStyle(fontSize: 14)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addText(BuildContext context) => _openSheet(
        context,
        (sheet) => TextEditor(
          color: _readableOn(studio.model.design.color),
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
          color: _readableOn(studio.model.design.color),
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
        height: 0.42,
      );

  Future<void> _openFabrics(BuildContext context) => _openSheet(
        context,
        (_) => _FabricSheet(studio: studio),
        height: 0.36,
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

/// Black or white, whichever can be seen on [background].
Color _readableOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.light
        ? AppColors.ink
        : Colors.white;

Future<void> _openSheet(
  BuildContext context,
  WidgetBuilder builder, {
  double height = 0.8,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      backgroundColor: const Color(0xffF5F5F5),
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
    final model = studio.model;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Color', onDone: () => Navigator.pop(context)),
      body: ListenableBuilder(
        listenable: model,
        builder: (_, __) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in studio.product.colors)
                  _Swatch(
                    color: color,
                    isSelected: color == model.design.color,
                    onTap: () => model.setColor(color),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ColorPickerButton(
              label: 'Any Color',
              color: model.design.color,
              onChanged: model.setColor,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Product color ${colorToHex(color)}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              width: isSelected ? 3 : 1,
              color: isSelected ? AppColors.primary : Colors.black26,
            ),
          ),
          child: isSelected
              ? Icon(Icons.check, color: _readableOn(color), size: 20)
              : null,
        ),
      ),
    );
  }
}

class _FabricSheet extends StatelessWidget {
  const _FabricSheet({required this.studio});

  final StudioController studio;

  @override
  Widget build(BuildContext context) {
    final model = studio.model;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Fabric', onDone: () => Navigator.pop(context)),
      body: ListenableBuilder(
        listenable: model,
        builder: (_, __) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                for (final fabric in studio.product.fabrics)
                  ButtonSegment(value: fabric.id, label: Text(fabric.name)),
              ],
              selected: {model.design.fabric},
              onSelectionChanged: (value) => model.setFabric(value.single),
            ),
            const SizedBox(height: 16),
            const Text(
              'Shows how the fabric looks. The print shop decides which '
              'materials it can offer.',
              style: TextStyle(fontSize: 15, color: AppColors.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}
