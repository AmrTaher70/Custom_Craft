import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/features/design/tools/photo_palette.dart';
import 'package:custom_craft/studio/model/json_values.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart' show ColorPicker;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Colours that go well together.
const _palettes = <String, List<int>>{
  'Basics': [
    ...[
      0xFFFFFF,
      0xBDBDBD,
      0x616161,
      0x212121,
      0x000000,
      0x1F3A5F,
      0x2E7D32
    ], //
    ...[
      0xC62828,
      0xF9A825,
      0xEF6C00,
      0x6A1B9A,
      0xD81B60,
      0x6D4C41,
      0x00838F
    ], //
  ],
  'Custom Craft': [0x1E454E, 0x2B6673, 0xA9DAD5, 0xF58A2B, 0xE4474B, 0xF7C948],
  'Retro': [0x264653, 0x2A9D8F, 0xE9C46A, 0xF4A261, 0xE76F51, 0xF1E3C6],
  'Pastel': [0xFFD6E0, 0xFFEFCF, 0xD9F2D0, 0xCFE8F9, 0xE2D6F9, 0xFFF9E8],
  'Neon': [0xFF2079, 0xFFE600, 0x39FF14, 0x00E5FF, 0xB026FF, 0xFF6A00],
  'Earth': [0x5B4636, 0x8A6E4B, 0xC2A878, 0x6B705C, 0xA5A58D, 0xEDE0D4],
  'Ocean': [0x03045E, 0x0077B6, 0x00B4D8, 0x90E0EF, 0xCAF0F8, 0xF4A896],
};

/// The colours that the user keeps on this device.
abstract final class SavedColors {
  static const _key = 'savedColors';
  static const _most = 21;

  static Future<List<Color>> load() async {
    final store = await SharedPreferences.getInstance();
    return [
      for (final hex in store.getStringList(_key) ?? const <String>[])
        colorFromHex(hex),
    ];
  }

  /// The newest comes first.
  static Future<void> save(List<Color> colors) async {
    final store = await SharedPreferences.getInstance();
    await store.setStringList(
      _key,
      [for (final color in colors.take(_most)) colorToHex(color)],
    );
  }
}

enum _Page { swatches, mixer, photo }

/// Picks a colour from palettes, the user's own colours, a mixer, a code or a
/// photo. Every touch is passed on at once, so the result can be seen.
class ColorDialog extends StatefulWidget {
  const ColorDialog({
    super.key,
    required this.title,
    required this.color,
    required this.onChanged,
  });

  final String title;
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<ColorDialog> {
  late Color _color = widget.color;
  late final _code = TextEditingController(text: colorToHex(widget.color));
  _Page _page = _Page.swatches;
  List<Color> _saved = const [];
  List<Color>? _ofPhoto;
  bool _hasPhotoFailed = false;

  @override
  void initState() {
    super.initState();
    SavedColors.load().then((colors) {
      if (mounted) setState(() => _saved = colors);
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _pick(Color color, {bool isTyped = false}) {
    setState(() => _color = color);
    if (!isTyped) _code.text = colorToHex(color);
    widget.onChanged(color);
  }

  void _typed(String text) {
    var digits = text.replaceAll('#', '');
    if (digits.length == 3) digits = digits.split('').map((d) => d * 2).join();
    if (digits.length == 6) _pick(colorFromHex('#$digits'), isTyped: true);
  }

  void _keep(List<Color> colors) {
    setState(() => _saved = colors);
    SavedColors.save(colors);
  }

  void _toggleSaved() => _keep([
        if (!_saved.contains(_color)) _color,
        for (final color in _saved)
          if (color != _color) color,
      ]);

  Future<void> _readPhoto(Future<Uint8List?> Function() load) async {
    try {
      final bytes = await load();
      if (bytes == null) return;
      final colors = await colorsOfPhoto(bytes);
      if (mounted) {
        setState(() {
          _ofPhoto = colors;
          _hasPhotoFailed = false;
        });
      }
    } catch (error) {
      debugPrint('Could not read the colors of the photo: $error');
      if (mounted) setState(() => _hasPhotoFailed = true);
    }
  }

  Future<Uint8List?> _choosePhoto() async =>
      (await ImagePicker().pickImage(source: ImageSource.gallery))
          ?.readAsBytes();

  @override
  Widget build(BuildContext context) {
    final isSaved = _saved.contains(_color);
    return Dialog(
      backgroundColor: AppColors.card,
      insetPadding: const EdgeInsets.all(Gaps.m),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(Gaps.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTextStyles.pageTitle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
              const SizedBox(height: Gaps.s),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.black26),
                    ),
                  ),
                  const SizedBox(width: Gaps.m),
                  Expanded(
                    child: TextField(
                      controller: _code,
                      decoration: const InputDecoration(
                        labelText: 'HEX',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp('[#0-9a-fA-F]'),
                        ),
                        LengthLimitingTextInputFormatter(7),
                      ],
                      onChanged: _typed,
                    ),
                  ),
                  const SizedBox(width: Gaps.s),
                  IconButton(
                    tooltip: isSaved ? 'Forget this color' : 'Save this color',
                    icon: Icon(isSaved ? Icons.star : Icons.star_outline),
                    color: AppColors.orange,
                    onPressed: _toggleSaved,
                  ),
                ],
              ),
              const SizedBox(height: Gaps.m),
              SegmentedButton<_Page>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Page.swatches, label: Text('Colors')),
                  ButtonSegment(value: _Page.mixer, label: Text('Mixer')),
                  ButtonSegment(value: _Page.photo, label: Text('Photo')),
                ],
                selected: {_page},
                onSelectionChanged: (pages) =>
                    setState(() => _page = pages.single),
              ),
              const SizedBox(height: Gaps.m),
              Flexible(
                child: SingleChildScrollView(
                  child: switch (_page) {
                    _Page.swatches => _swatches(),
                    _Page.mixer => ColorPicker(
                        pickerColor: _color,
                        onColorChanged: _pick,
                        enableAlpha: false,
                        labelTypes: const [],
                        pickerAreaHeightPercent: 0.7,
                      ),
                    _Page.photo => _photo(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _swatches() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_saved.isNotEmpty) _row('Saved', _saved),
          for (final MapEntry(key: name, value: colors) in _palettes.entries)
            _row(name, [for (final rgb in colors) Color(0xff000000 | rgb)]),
        ],
      );

  Widget _row(String name, List<Color> colors) => Padding(
        padding: const EdgeInsets.only(bottom: Gaps.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: AppTextStyles.small),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final color in colors)
                  ColorSwatchButton(
                    color: color,
                    label: 'Color ${colorToHex(color)}',
                    size: 40,
                    isSelected: color == _color,
                    onTap: () => _pick(color),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _photo() {
    final photos = context.read<StudioModel>().images.values;
    final colors = _ofPhoto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Take colors from a photo.',
          style: AppTextStyles.small,
        ),
        const SizedBox(height: Gaps.s),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final photo in photos)
              Semantics(
                button: true,
                label: 'Photo of this design',
                child: GestureDetector(
                  onTap: () => _readPhoto(() async => photo),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      photo,
                      width: 56,
                      height: 56,
                      cacheWidth: 168,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => _readPhoto(_choosePhoto),
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Choose a photo'),
            ),
          ],
        ),
        const SizedBox(height: Gaps.m),
        if (_hasPhotoFailed)
          const Text('Could not open the photo', style: AppTextStyles.small)
        else if (colors != null)
          _row(
            colors.isEmpty ? 'This photo has no colors' : 'In this photo',
            colors,
          ),
      ],
    );
  }
}
