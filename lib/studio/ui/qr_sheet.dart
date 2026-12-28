import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/element_pictures.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// Makes a QR code of a link or a text.
class QrSheet extends StatefulWidget {
  const QrSheet({
    super.key,
    required this.cloth,
    required this.onDone,
    this.current,
  });

  /// The colour behind a code that has no background.
  final Color cloth;
  final QrContent? current;
  final ValueChanged<QrContent> onDone;

  @override
  State<QrSheet> createState() => _QrSheetState();
}

class _QrSheetState extends State<QrSheet> {
  /// Longer texts have squares too small to print on cloth.
  static const _longest = 200;

  late final _data = TextEditingController(text: widget.current?.data);
  late Color _color = widget.current?.color ?? Colors.black;
  late Color _background = widget.current?.background ?? Colors.white;
  late bool _hasBackground =
      widget.current == null || widget.current?.background != null;

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  QrContent? get _content {
    final data = _data.text.trim();
    return data.isEmpty
        ? null
        : QrContent(
            data: data,
            color: _color,
            background: _hasBackground ? _background : null,
          );
  }

  /// Phones look for dark squares on a light ground.
  String? get _problem {
    final ground = _hasBackground ? _background : widget.cloth;
    final (dark, light) =
        (_color.computeLuminance(), ground.computeLuminance());
    if ((light + 0.05) / (dark + 0.05) >= 3) return null;
    return dark > light
        ? 'Many phones cannot read light squares on a dark ground.'
        : 'The two colors are too alike for phones to read the code.';
  }

  void _done() {
    if (_content case final content?) widget.onDone(content);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final problem = _problem;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'QR code', onDone: _done),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.m),
        children: [
          Center(
            child: Container(
              width: 200,
              height: 200,
              padding: const EdgeInsets.all(Gaps.m),
              decoration: BoxDecoration(
                color: widget.cloth,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: content == null
                  ? const Icon(
                      Icons.qr_code_2,
                      size: 96,
                      color: AppColors.mutedText,
                    )
                  : CustomPaint(painter: _QrPainter(content)),
            ),
          ),
          const SizedBox(height: Gaps.m),
          TextField(
            controller: _data,
            autofocus: widget.current == null,
            maxLength: _longest,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Link or text',
              hintText: 'https://',
            ),
            onChanged: (_) => setState(() {}),
          ),
          ColorPickerButton(
            label: 'Code color',
            color: _color,
            onChanged: (color) => setState(() => _color = color),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Background', style: AppTextStyles.label),
            value: _hasBackground,
            onChanged: (value) => setState(() => _hasBackground = value),
          ),
          if (_hasBackground)
            ColorPickerButton(
              label: 'Background color',
              color: _background,
              onChanged: (color) => setState(() => _background = color),
            ),
          const SizedBox(height: Gaps.m),
          Text(
            problem ??
                'Keep the code at least 3 cm wide, and scan it once from the '
                    'screen before you print.',
            style: AppTextStyles.small.copyWith(
              color: problem == null ? null : AppColors.red,
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.content);

  final QrContent content;

  @override
  void paint(Canvas canvas, Size size) => paintQr(canvas, size, content);

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.content.toJson().toString() != content.toJson().toString();
}
