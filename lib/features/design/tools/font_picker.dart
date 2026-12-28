import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';

/// Every font, shown in its own letters: English on one page, Arabic on the
/// other.
class FontPicker extends StatefulWidget {
  const FontPicker({
    super.key,
    required this.font,
    required this.isArabic,
    required this.onScriptChanged,
    required this.onChanged,
  });

  final String font;
  final bool isArabic;
  final ValueChanged<bool> onScriptChanged;
  final ValueChanged<String> onChanged;

  @override
  State<FontPicker> createState() => _FontPickerState();
}

class _FontPickerState extends State<FontPicker> {
  static const _cardWidth = 104.0;
  static const _space = 10.0;

  late ScrollController _scroll = _startAtChosen();

  List<String> get _fonts =>
      widget.isArabic ? TextFonts.arabic : TextFonts.latin;

  ScrollController _startAtChosen() {
    final chosen = _fonts.indexOf(widget.font);
    return ScrollController(
      initialScrollOffset:
          chosen < 2 ? 0 : (chosen - 1) * (_cardWidth + _space),
    );
  }

  @override
  void didUpdateWidget(FontPicker old) {
    super.didUpdateWidget(old);
    if (old.isArabic == widget.isArabic) return;
    // The list with the old one is still there until the next frame.
    final before = _scroll;
    WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
    _scroll = _startAtChosen();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final fonts = _fonts;
    final sample = isArabic ? 'أبجد' : 'Abc';
    final chosen = fonts.indexOf(widget.font);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Font', style: AppTextStyles.label)),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('English')),
                ButtonSegment(value: true, label: Text('Arabic')),
              ],
              selected: {isArabic},
              onSelectionChanged: (value) =>
                  widget.onScriptChanged(value.single),
            ),
          ],
        ),
        const SizedBox(height: Gaps.s),
        SizedBox(
          height: 44 + 40 * textScale,
          child: ListView.separated(
            key: ValueKey(isArabic),
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: fonts.length,
            separatorBuilder: (_, __) => const SizedBox(width: _space),
            itemBuilder: (_, i) => SizedBox(
              width: _cardWidth,
              child: AppCard(
                isSelected: i == chosen,
                onTap: () => widget.onChanged(fonts[i]),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ExcludeSemantics(
                            child: Text(
                              sample,
                              style: TextFonts.style(
                                fonts[i],
                                sample,
                                fontSize: 24,
                                color: AppColors.icon,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        fonts[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.small.copyWith(
                          color: AppColors.icon,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
