import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/features/design/tools/font_picker.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Writes text on the product, with its own font, colour and alignment.
class TextTool extends StatelessWidget {
  const TextTool({super.key});

  @override
  Widget build(BuildContext context) {
    final design = context.read<DesignModel>();
    return TextEditor(
      text: design.text,
      color: design.textColor,
      align: design.textAlign,
      font: design.font,
      background: design.productColor ?? TextEditor.anyProduct,
      onDone: design.setText,
    );
  }
}

typedef TextChanged = void Function({
  required String text,
  required Color color,
  required TextAlign align,
  required String font,
});

/// The page where a text is written and styled.
class TextEditor extends StatefulWidget {
  const TextEditor({
    super.key,
    this.text = '',
    this.color = Colors.white,
    this.align = TextAlign.center,
    this.font = 'Bitter',
    this.background = anyProduct,
    required this.onDone,
  });

  /// Dark enough to read the default white text on.
  static const anyProduct = Color(0xff616161);

  final String text;
  final Color color;
  final TextAlign align;
  final String font;

  /// The colour of the product, so that the text looks as it will on it.
  final Color background;
  final TextChanged onDone;

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  late final _text = TextEditingController(text: widget.text);
  late Color _color = widget.color;
  late TextAlign _align = widget.align;
  late String _font = widget.font;
  late bool _showsArabic = TextFonts.arabic.contains(widget.font);
  late bool _hadArabic = TextFonts.hasArabic(widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String text) => setState(() {
        final hasArabic = TextFonts.hasArabic(text);
        // The first Arabic letter brings an Arabic font.
        if (hasArabic && !_hadArabic && !TextFonts.arabic.contains(_font)) {
          _font = TextFonts.arabic.first;
          _showsArabic = true;
        }
        _hadArabic = hasArabic;
      });

  void _done() {
    widget.onDone(text: _text.text, color: _color, align: _align, font: _font);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final style = TextFonts.style(
      _font,
      _text.text,
      fontSize: 28,
      color: _color,
    );
    final readable = readableOn(widget.background);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Text', onDone: _done),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Container(
            height: 180,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: widget.background,
              border: Border.all(color: AppColors.divider),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Semantics(
              label: 'Text on the product',
              child: TextField(
                controller: _text,
                autofocus: true,
                maxLines: null,
                onChanged: _typed,
                textAlign: _align,
                textDirection: TextFonts.directionOf(_text.text),
                style: style,
                cursorColor: readable,
                decoration: InputDecoration(
                  hintText: 'Type your text',
                  hintStyle: style.copyWith(
                    color: readable.withValues(alpha: 0.75),
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FontPicker(
            font: _font,
            isArabic: _showsArabic,
            onScriptChanged: (isArabic) =>
                setState(() => _showsArabic = isArabic),
            onChanged: (font) => setState(() => _font = font),
          ),
          const SizedBox(height: 16),
          SegmentedButton<TextAlign>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: TextAlign.left,
                tooltip: 'Left',
                icon: Icon(Icons.format_align_left),
              ),
              ButtonSegment(
                value: TextAlign.center,
                tooltip: 'Center',
                icon: Icon(Icons.format_align_center),
              ),
              ButtonSegment(
                value: TextAlign.right,
                tooltip: 'Right',
                icon: Icon(Icons.format_align_right),
              ),
            ],
            selected: {_align},
            onSelectionChanged: (value) =>
                setState(() => _align = value.single),
          ),
          const Divider(height: 32),
          ColorPickerButton(
            label: 'Text color',
            color: _color,
            onChanged: (color) => setState(() => _color = color),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
