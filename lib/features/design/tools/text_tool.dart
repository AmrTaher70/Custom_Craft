import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

const _fonts = [
  'Roboto',
  'Open Sans',
  'Lato',
  'Raleway',
  'Montserrat',
  'Oswald',
  'Merriweather',
  'Ubuntu',
  'Zilla Slab',
  'Bitter',
  'Anton',
  'Teko',
  'Dancing Script',
  'Pacifico',
  'Shadows Into Light',
  'Righteous',
  'Merienda',
  'Rubik Moonrocks',
];

/// Writes text on the product, with its own font, colour and alignment.
class TextTool extends StatefulWidget {
  const TextTool({super.key});

  @override
  State<TextTool> createState() => _TextToolState();
}

class _TextToolState extends State<TextTool> {
  late final TextEditingController _text;
  late Color _color;
  late TextAlign _align;
  late String _font;

  @override
  void initState() {
    super.initState();
    final design = context.read<DesignModel>();
    _text = TextEditingController(text: design.text);
    _color = design.textColor;
    _align = design.textAlign;
    _font = design.font;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    context
        .read<DesignModel>()
        .setText(text: _text.text, color: _color, align: _align, font: _font);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.getFont(_font, fontSize: 28, color: _color);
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
              // Dark enough to read the default white text on.
              color: const Color(0xff9A9A9A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: _text,
              autofocus: true,
              maxLines: null,
              textAlign: _align,
              style: style,
              cursorColor: _color,
              decoration: InputDecoration(
                hintText: 'Type your text',
                hintStyle: style.copyWith(color: Colors.white70),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            // ignore: deprecated_member_use, initialValue needs a newer Flutter
            value: _font,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Font',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final font in _fonts)
                DropdownMenuItem(value: font, child: Text(font)),
            ],
            onChanged: (font) => setState(() => _font = font!),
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
            label: 'Text Color',
            color: _color,
            onChanged: (color) => setState(() => _color = color),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
