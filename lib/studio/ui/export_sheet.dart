import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/design/tools/color_picker_button.dart';
import 'package:custom_craft/services/picture_saver.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/surface/picture_sheet.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_loader.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum _Backdrop {
  none('See-through'),
  studio('Studio'),
  color('One color');

  const _Backdrop(this.label);

  final String label;
}

/// Makes pictures of the design from the sides that the user chooses.
class ExportSheet extends StatefulWidget {
  const ExportSheet({super.key, required this.studio, required this.name});

  /// The sizes to choose from, by the height in pixels.
  static const heights = {1024: 'Normal', 2048: 'Large', 4096: 'Extra large'};

  final StudioController studio;

  /// Of the design. The files are named after it.
  final String name;

  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  static const _previewHeight = 320;

  late final _product = widget.studio.product;
  late final _views = <(String, StudioCamera)>[
    for (final ProductSide(:label, :yaw) in _product.sides)
      (label, StudioCamera(yaw: yaw)),
    ('My view', widget.studio.camera),
  ];
  final Map<int, ui.Image> _previews = {};
  late final Set<int> _chosen = {
    for (final (i, side) in _product.sides.indexed)
      if (_product.export.sides.contains(side)) i,
  };
  late int _height = _product.export.height;
  _Backdrop _backdrop = _Backdrop.none;
  Color _color = Colors.white;
  bool _isTogether = false;

  /// How many pictures are finished, while they are made.
  int? _finished;

  @override
  void initState() {
    super.initState();
    _loadPreviews();
  }

  @override
  void dispose() {
    for (final preview in _previews.values) {
      preview.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPreviews() async {
    var i = 0;
    try {
      await widget.studio.takePictures(
        [for (final (_, camera) in _views) camera],
        layoutFor(1, _previewHeight).cell,
        (image) async {
          if (mounted) setState(() => _previews[i++] = image.clone());
        },
      );
    } catch (error) {
      // The sides can be chosen by their names as well.
      debugPrint('Could not make the previews: $error');
    }
  }

  Decoration? get _background => switch (_backdrop) {
        _Backdrop.none => null,
        _Backdrop.studio =>
          const BoxDecoration(gradient: StudioBackdrop.gradient),
        _Backdrop.color => BoxDecoration(color: _color),
      };

  Future<void> _save() async {
    final saver = context.read<PictureSaver>();
    final chosen = _chosen.toList()..sort();
    final isTogether = _isTogether && chosen.length > 1;
    setState(() => _finished = 0);
    PictureSheet newSheet() => PictureSheet(
          isTogether ? chosen.length : 1,
          _height,
          background: _background,
        );
    var sheet = newSheet();
    String message;
    try {
      await widget.studio.takePictures(
        [for (final i in chosen) _views[i].$2],
        sheet.cell,
        (image) async {
          sheet.add(image);
          final done = _finished! + 1;
          if (!isTogether) {
            await _store(saver, sheet, _views[chosen[done - 1]].$1);
            if (done < chosen.length) sheet = newSheet();
          } else if (done == chosen.length) {
            await _store(saver, sheet, 'all sides');
          }
          if (mounted) setState(() => _finished = done);
        },
      );
      message = isTogether || chosen.length == 1
          ? 'The picture is in ${saver.place}'
          : '${chosen.length} pictures are in ${saver.place}';
    } on PictureNotAllowed {
      message = 'Allow Custom Craft to save photos in your phone’s settings, '
          'and try again.';
    } catch (error) {
      debugPrint('Could not export the design: $error');
      message = _height > 1024
          ? 'The pictures could not be made. A smaller size may work.'
          : 'The pictures could not be made.';
    }
    if (!mounted) return;
    setState(() => _finished = null);
    Navigator.pop(context);
    showMessage(context, message);
  }

  Future<void> _store(
      PictureSaver saver, PictureSheet sheet, String side) async {
    final image = await sheet.finish();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await saver.save(data!.buffer.asUint8List(), fileName(widget.name, side));
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _finished != null;
    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const ToolAppBar(title: 'Export pictures'),
        body: AbsorbPointer(
          absorbing: isBusy,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(Gaps.m),
                  children: [
                    _viewGrid(),
                    const SizedBox(height: Gaps.l),
                    _title('Background'),
                    _choices(
                      _Backdrop.values,
                      _backdrop,
                      (backdrop) => backdrop.label,
                      (backdrop) => _backdrop = backdrop,
                    ),
                    if (_backdrop == _Backdrop.color)
                      Padding(
                        padding: const EdgeInsets.only(top: Gaps.s),
                        child: ColorPickerButton(
                          label: 'Background color',
                          color: _color,
                          onChanged: (color) => setState(() => _color = color),
                        ),
                      ),
                    const SizedBox(height: Gaps.l),
                    _title('Size'),
                    _choices(
                      ExportSheet.heights.keys,
                      _height,
                      (height) => ExportSheet.heights[height]!,
                      (height) => _height = height,
                    ),
                    const SizedBox(height: Gaps.s),
                    Text(_sizeNote, style: AppTextStyles.small),
                    if (_chosen.length > 1)
                      SwitchListTile(
                        contentPadding: const EdgeInsets.only(top: Gaps.s),
                        title: const Text(
                          'All sides in one picture',
                          style: AppTextStyles.label,
                        ),
                        value: _isTogether,
                        onChanged: (value) =>
                            setState(() => _isTogether = value),
                      ),
                  ],
                ),
              ),
              _bottom(isBusy),
            ],
          ),
        ),
      ),
    );
  }

  String get _sizeNote {
    final count = _isTogether ? math.max(1, _chosen.length) : 1;
    final (:columns, :rows, :cell) = layoutFor(count, _height);
    return '${cell.width.round() * columns} x ${cell.height.round() * rows} '
        'pixels, PNG';
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: Gaps.s),
        child: Text(text, style: AppTextStyles.label),
      );

  Widget _choices<T>(
    Iterable<T> values,
    T current,
    String Function(T value) labelOf,
    void Function(T value) onChoose,
  ) =>
      Wrap(
        spacing: Gaps.s,
        runSpacing: Gaps.s,
        children: [
          for (final value in values)
            ChoiceChip(
              label: Text(labelOf(value)),
              selected: value == current,
              onSelected: (_) => setState(() => onChoose(value)),
            ),
        ],
      );

  Widget _viewGrid() => LayoutBuilder(
        builder: (_, constraints) {
          final columns = constraints.maxWidth < 520 ? 3 : _views.length;
          final width =
              (constraints.maxWidth - Gaps.s * (columns - 1)) / columns;
          return Wrap(
            spacing: Gaps.s,
            runSpacing: Gaps.s,
            children: [
              for (final (i, (label, _)) in _views.indexed)
                SizedBox(width: width, child: _view(i, label)),
            ],
          );
        },
      );

  Widget _view(int i, String label) {
    final isChosen = _chosen.contains(i);
    return AppCard(
      isSelected: isChosen,
      onTap: () =>
          setState(() => isChosen ? _chosen.remove(i) : _chosen.add(i)),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: pictureAspect,
            child: DecoratedBox(
              decoration:
                  _background ?? const BoxDecoration(color: AppColors.card),
              child: RawImage(image: _previews[i]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isChosen ? Icons.check_circle : Icons.circle_outlined,
                  size: 18,
                  color: isChosen ? AppColors.primary : AppColors.mutedText,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.small,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottom(bool isBusy) {
    final count = _chosen.length;
    final isOne = count == 1 || _isTogether;
    return Container(
      color: AppColors.card,
      padding: const EdgeInsets.all(Gaps.m),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: isBusy || count == 0 ? null : _save,
            icon: isBusy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(
              isBusy
                  ? 'Making picture ${math.min(_finished! + 1, count)} of '
                      '$count'
                  : count == 0
                      ? 'Choose a side'
                      : isOne
                          ? 'Save picture'
                          : 'Save $count pictures',
            ),
          ),
        ),
      ),
    );
  }
}

/// A file name that every device accepts, such as "beach-shirt-front".
String fileName(String design, String side) {
  final words = '$design $side'
      .toLowerCase()
      // Letters of all languages are fine. Signs like / and : are not.
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-');
  return words.replaceAll(RegExp(r'^-|-$'), '');
}
