import 'dart:typed_data';

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _ideas = [
  'A red dragon breathing fire',
  'Sunflowers painted in watercolor',
  'A cat in a space suit, as a sticker',
];

/// Creates a picture from a description and puts it on the product.
class AiTool extends StatefulWidget {
  const AiTool({super.key, this.onImage});

  /// Where the picture goes. Without it, it becomes a layer of the 2D design.
  final ValueChanged<Uint8List>? onImage;

  @override
  State<AiTool> createState() => _AiToolState();
}

class _AiToolState extends State<AiTool> {
  final _prompt = TextEditingController();
  bool _isLoading = false;
  bool _isCutOut = false;
  String? _error;

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final prompt = _prompt.text.trim();
    if (prompt.isEmpty) {
      setState(() => _error = 'Describe the picture first.');
      return;
    }
    final onImage = widget.onImage ?? context.read<DesignModel>().setAiImage;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final ai = context.read<AiService>();
      var image = await ai.draw(prompt);
      if (_isCutOut && mounted) {
        try {
          image = await ai.cutOut(image);
        } on AiException catch (error) {
          // The picture itself is still good.
          if (mounted) showMessage(context, error.message);
        }
      }
      if (!mounted) return; // The user closed the tool.
      onImage(image);
      Navigator.pop(context);
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSetUp = context.read<AiService>().isSetUp;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ToolAppBar(title: 'AI'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(
            Icons.auto_fix_high_outlined,
            size: 64,
            color: AppColors.primary,
          ),
          const SizedBox(height: 16),
          Text(
            isSetUp
                ? 'Describe a picture in English or Arabic, and AI draws it '
                    'for your design.'
                : 'AI images are not set up yet.\n'
                    'Photos, text and pictures work without them.',
            textAlign: TextAlign.center,
            style: AppTextStyles.hint,
          ),
          const SizedBox(height: 24),
          if (isSetUp) ..._form(),
        ],
      ),
    );
  }

  List<Widget> _form() => [
        TextField(
          controller: _prompt,
          enabled: !_isLoading,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          textDirection: TextFonts.directionOf(_prompt.text),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'What should it show?',
            alignLabelWithHint: true,
            errorText: _error,
            errorMaxLines: 3,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: Gaps.s),
        Wrap(
          spacing: Gaps.s,
          runSpacing: Gaps.s,
          children: [
            for (final idea in _ideas)
              ActionChip(
                label: Text(idea),
                onPressed: _isLoading
                    ? null
                    : () => setState(() => _prompt.text = idea),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Without background', style: AppTextStyles.label),
          subtitle: const Text('Good for stickers and single things'),
          value: _isCutOut,
          onChanged:
              _isLoading ? null : (value) => setState(() => _isCutOut = value),
        ),
        const SizedBox(height: Gaps.s),
        SubmitButton(
          label: 'Generate',
          isLoading: _isLoading,
          onPressed: _generate,
        ),
      ];
}
