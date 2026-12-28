import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/studio/library/library.dart';
import 'package:custom_craft/studio/library/library_picture.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/tinted_picture.dart';
import 'package:flutter/material.dart';

/// Finds a shape, a graphic or an icon, and shows it on the product's colour
/// before it is added.
class LibrarySheet extends StatefulWidget {
  const LibrarySheet({
    super.key,
    required this.color,
    required this.background,
    required this.onDone,
    this.current,
  });

  final Color color;
  final Color background;

  /// What is being replaced, if anything.
  final PictureContent? current;
  final ValueChanged<PictureContent> onDone;

  @override
  State<LibrarySheet> createState() => _LibrarySheetState();
}

class _LibrarySheetState extends State<LibrarySheet> {
  final _search = TextEditingController();
  late Color _color = widget.current?.color ?? widget.color;
  late PictureContent? _chosen = widget.current;
  Library? _library;
  bool _hasFailed = false;
  String _category = 'Shapes';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final library = await Library.load();
      if (mounted) setState(() => _library = library);
    } catch (error) {
      debugPrint('Could not open the library: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _done() {
    if (_chosen case PictureContent(:final type, :final asset)) {
      widget.onDone(PictureContent(type: type, asset: asset, color: _color));
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final library = _library;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ToolAppBar(title: 'Library', onDone: _done),
      body: library == null
          ? Center(
              child: _hasFailed
                  ? const Text('Could not open the library')
                  : const CircularProgressIndicator(),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Search, for example "cat"',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear the search',
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(_search.clear),
                            ),
                      filled: true,
                      fillColor: AppColors.card,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (_search.text.trim().isEmpty) _categories(library),
                Expanded(child: _grid(library)),
                _preview(library),
              ],
            ),
    );
  }

  Widget _categories(Library library) => SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
          children: [
            for (final category in library.categories.keys)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(category),
                  selected: category == _category,
                  onSelected: (_) => setState(() => _category = category),
                ),
              ),
          ],
        ),
      );

  Widget _grid(Library library) {
    final items = library.find(_search.text, _category);
    if (items.isEmpty) {
      return const Center(
        child: Text('Nothing found. Try another word.'),
      );
    }
    return GridView.builder(
      // A new list starts at its top.
      key: ValueKey((_category, _search.text)),
      padding: const EdgeInsets.all(Gaps.m),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 82,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) {
        final item = items[index];
        final isChosen = item.id == _chosen?.asset;
        return Semantics(
          button: true,
          selected: isChosen,
          label: item.name,
          child: Tooltip(
            message: item.name,
            excludeFromSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(
                () => _chosen = PictureContent(
                  type: item.type,
                  asset: item.id,
                  color: _color,
                ),
              ),
              child: Ink(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    width: 2,
                    color: isChosen ? AppColors.primary : Colors.transparent,
                  ),
                ),
                child: LibraryPicture(item, color: AppColors.ink),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _preview(Library library) {
    final asset = _chosen?.asset;
    return Container(
      color: AppColors.card,
      padding: const EdgeInsets.all(12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Container(
              width: 92,
              height: 92,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: switch (asset) {
                null => null,
                _ when Library.has(asset) =>
                  LibraryPicture(library.item(asset), color: _color),
                _ => TintedPicture.flat(asset, color: _color),
              },
            ),
            const SizedBox(width: Gaps.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    switch (asset) {
                      null => 'Choose something to add',
                      _ when Library.has(asset) => library.item(asset).name,
                      _ => 'Current picture',
                    },
                    style: AppTextStyles.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: Gaps.s),
                  ColorPickerButton(
                    label: 'Color',
                    color: _color,
                    onChanged: (color) => setState(() => _color = color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
