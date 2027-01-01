import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/models/print_shop.dart';
import 'package:custom_craft/services/picture_saver.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/surface/print_files.dart';
import 'package:custom_craft/studio/surface/print_sheet.dart';
import 'package:custom_craft/studio/ui/export_sheet.dart' show fileName;
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/page_note.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Makes one flat file for each printed area of a design, and a sheet that
/// tells the print shop what goes where.
class PrintFilesScreen extends StatefulWidget {
  const PrintFilesScreen({super.key, required this.design, this.shop});

  /// With a [DesignSubject.document].
  final DesignSubject design;

  /// Who the files are for, if that is known.
  final PrintShop? shop;

  @override
  State<PrintFilesScreen> createState() => _PrintFilesScreenState();
}

/// What the user chose for one area.
class _Choice {
  _Choice(this.area, this.preview)
      : width = TextEditingController(
          text: (area.bounds.width * 100).toStringAsFixed(1),
        );

  final PrintArea area;
  final ui.Image preview;
  final TextEditingController width;
  bool isIncluded = true;

  /// In centimetres. Null while it is not a size that can be printed.
  double? get centimetres {
    final value = double.tryParse(width.text.trim().replaceAll(',', '.'));
    return value != null && value >= 0.5 && value <= 200 ? value : null;
  }

  double heightFor(double width) =>
      width * area.bounds.height / area.bounds.width;

  void dispose() {
    preview.dispose();
    width.dispose();
  }
}

class _PrintFilesScreenState extends State<PrintFilesScreen> {
  /// Photos with less than this look blurry from close by.
  static const _sharpEnough = 150;

  late final _document = widget.design.document!;
  late final _requirements = widget.shop?.confirmed?.requirements;
  late final int _dpi = math.max(300, _requirements?.minDpi ?? 0);

  late PrintFiles _files;
  List<_Choice>? _choices;

  /// The names of photos that are no longer on the device.
  List<String> _missing = const [];
  bool _hasFailed = false;

  /// How many files are finished, while they are made.
  int? _finished;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    for (final choice in _choices ?? const <_Choice>[]) {
      choice.dispose();
    }
    super.dispose();
  }

  Future<void> _prepare() async {
    final choices = <_Choice>[];
    try {
      final photos =
          await widget.design.loadPhotos?.call() ?? const <String, Uint8List>{};
      final style =
          Catalog.current.product(_document.productId).style(_document.style);
      final garment = await Catalog.current.garment(style);
      final isOlder = _document.modelVersion != style.modelVersion;
      final missing = <String>[];
      final elements = <DesignElement>[];
      for (final element in _document.elements) {
        if (!element.visible) continue;
        if (element.content case ImageContent(:final file)
            when !photos.containsKey(file)) {
          missing.add(element.name);
          continue;
        }
        elements.add(
          isOlder
              ? element.copyWith(anchor: garment.adopt(element.anchor))
              : element,
        );
      }
      final files = await PrintFiles.of(
        _document.copyWith(elements: elements),
        garment,
        (file) async => photos[file]!,
      );
      for (final area in files.areas) {
        final Rect(:width, :longestSide) = area.bounds;
        choices.add(
          _Choice(area, await files.draw(area, 640 * width / longestSide)),
        );
      }
      if (mounted) {
        setState(() {
          _files = files;
          _choices = choices;
          _missing = missing;
        });
        return;
      }
    } catch (error) {
      debugPrint('Could not prepare the print files: $error');
      if (mounted) setState(() => _hasFailed = true);
    }
    for (final choice in choices) {
      choice.dispose();
    }
  }

  List<_Choice> get _included =>
      [...?_choices?.where((choice) => choice.isIncluded)];

  /// What to know about the file of [choice] when it is [width] cm wide.
  List<String> _warnings(_Choice choice, double width) {
    final area = choice.area;
    final height = choice.heightFor(width);
    final (maxWidth, maxHeight) =
        (_requirements?.maxWidth, _requirements?.maxHeight);
    return [
      for (final note in area.notes) note.text,
      for (final photo in area.photos)
        if (_photoDpi(photo, area, width) case final dpi
            when dpi < _sharpEnough)
          'The photo “${photo.name}” has only $dpi dots per inch at this '
              'size and may look blurry. Print it smaller or use a larger '
              'photo.',
      if (_realDpi(choice, width) case final dpi when dpi < _dpi)
        'At this size the file has $dpi dots per inch instead of $_dpi. '
            'It can’t be made any larger here.',
      if ((maxWidth != null && width > maxWidth) ||
          (maxHeight != null && height > maxHeight))
        '${widget.shop!.name} prints at most '
            '${[
          if (maxWidth != null) '${_short(maxWidth)} cm wide',
          if (maxHeight != null) '${_short(maxHeight)} cm high',
        ].join(' and ')}.',
    ];
  }

  static int _photoDpi(PrintPhoto photo, PrintArea area, double width) =>
      (photo.pixelsPerMetre * area.bounds.width / (width / 2.54)).round();

  int _realDpi(_Choice choice, double width) =>
      (PrintFiles.pixelsFor(choice.area, width, _dpi).width / (width / 2.54))
          .round();

  static String _short(double number) =>
      number.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');

  String _sizeOf(_Choice choice, double width) =>
      '${_short(width)} x ${_short(choice.heightFor(width))} cm';

  /// What these files are, for the page and for the print sheet.
  List<String> get _aboutFiles => [
        if (_requirements == null)
          'General-purpose files. No print shop has told us what it needs, '
              'so ask the shop to check them before it prints.'
        else
          'Made after what ${widget.shop!.name} has told us. Ask the shop to '
              'check them before it prints.',
        'PNG with a see-through background and sRGB colors. No bleed and no '
            'print color profile, so colors can come out differently.',
      ];

  List<String> get _shopNeeds => [
        if (_requirements?.fileType case final type?) 'File type: $type',
        if (_requirements?.colorProfile case final profile?)
          'Color profile: $profile',
        if (_requirements?.bleed case final bleed?)
          'Bleed: ${_short(bleed)} mm',
        if (_requirements?.notes case final notes?) notes,
      ];

  Future<void> _save() async {
    final saver = context.read<PictureSaver>();
    final font = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final included = _included;
    FocusScope.of(context).unfocus();
    setState(() => _finished = 0);
    String message;
    try {
      final used = <String, int>{};
      for (final choice in included) {
        final width = choice.centimetres!;
        final size = PrintFiles.pixelsFor(choice.area, width, _dpi);
        final image = await _files.draw(choice.area, size.width);
        // Two pieces can have the same name, and would replace each other.
        final count = used.update(
          choice.area.label,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        await saver.save(
          pngForPrint(await _png(image), size.width / width * 100),
          fileName(
            widget.design.name,
            '${choice.area.label} print${count > 1 ? ' $count' : ''}',
          ),
        );
        if (!mounted) return;
        setState(() => _finished = _finished! + 1);
      }
      await saver.save(
        await _png(await _sheet(included, font)),
        fileName(widget.design.name, 'print sheet'),
      );
      message = '${included.length + 1} files are in ${saver.place}';
    } on PictureNotAllowed {
      message = 'Allow Custom Craft to save photos in your phone’s settings, '
          'and try again.';
    } catch (error) {
      debugPrint('Could not make the print files: $error');
      message = 'The files could not be made. A smaller width may work.';
    }
    if (!mounted) return;
    setState(() => _finished = null);
    showMessage(context, message);
  }

  static Future<Uint8List> _png(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<ui.Image> _sheet(List<_Choice> included, String? font) {
    final product = Catalog.current.product(_document.productId);
    return drawPrintSheet(
      title: widget.design.name,
      fontFamily: font,
      cloth: _document.color,
      facts: [
        ('Product', product.name),
        ('Style', product.style(_document.style).name),
        if (product.sizes.isNotEmpty)
          ('Size', _document.size ?? 'not chosen yet'),
        (product.fabricTitle, product.fabric(_document.fabric).name),
        ('Color', colorToHex(_document.color)),
      ],
      areas: [
        for (final choice in included)
          SheetArea(
            area: choice.area,
            picture: choice.preview,
            lines: [
              '${_sizeOf(choice, choice.centimetres!)} '
                  '(${_pixels(choice, choice.centimetres!)})',
              ..._warnings(choice, choice.centimetres!),
            ],
          ),
      ],
      notes: [
        'The drawings show the flat pieces of the 3D model. They are not a '
            'cutting pattern, and the places are not measured on a real '
            'product.',
        if (_missing.isNotEmpty) _missingNote,
        ..._aboutFiles,
        ..._shopNeeds,
      ],
    );
  }

  String _pixels(_Choice choice, double width) {
    final size = PrintFiles.pixelsFor(choice.area, width, _dpi);
    return '${size.width.round()} x ${size.height.round()} pixels, '
        '${_realDpi(choice, width)} dots per inch';
  }

  String get _missingNote =>
      'Not in the files, because the photo is no longer on this device: '
      '${_missing.join(', ')}.';

  @override
  Widget build(BuildContext context) {
    final choices = _choices;
    final isBusy = _finished != null;
    return PopScope(
      canPop: !isBusy,
      child: Scaffold(
        appBar: const PageAppBar(
          title: 'Print files',
          leading: AppBackButton(),
        ),
        body: SafeArea(
          child: _hasFailed
              ? PageNote(
                  text: 'The print files could not be prepared.',
                  action: 'Try again',
                  onAction: () {
                    setState(() => _hasFailed = false);
                    _prepare();
                  },
                )
              : choices == null
                  ? const Center(child: CircularProgressIndicator())
                  : choices.isEmpty
                      ? PageNote(
                          text: _missing.isEmpty
                              ? 'There is nothing to print on this design yet.'
                              : _missingNote,
                        )
                      : AbsorbPointer(
                          absorbing: isBusy,
                          child: Column(
                            children: [
                              Expanded(child: _list(choices)),
                              _bottom(),
                            ],
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _list(List<_Choice> choices) => ListView(
        padding: const EdgeInsets.all(Gaps.m),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const Text(
            'One file for each printed area, and a sheet that shows the shop '
            'what goes where.',
            style: AppTextStyles.small,
          ),
          const SizedBox(height: Gaps.s),
          const Text(
            'The widths come from the 3D model and are not measured on a real '
            'product. Change them to what you and the shop agree on.',
            style: AppTextStyles.small,
          ),
          if (_missing.isNotEmpty) ...[
            const SizedBox(height: Gaps.s),
            _Warning(_missingNote),
          ],
          for (final choice in choices) ...[
            const SizedBox(height: Gaps.m),
            _card(choice),
          ],
          const SizedBox(height: Gaps.l),
          const Text('About these files', style: AppTextStyles.label),
          for (final line in [
            ..._aboutFiles,
            ..._shopNeeds,
            'Send them to the shop as files, not as photos. Chat apps make '
                'photos smaller and fill the see-through parts.',
          ])
            Padding(
              padding: const EdgeInsets.only(top: Gaps.s),
              child: Text(line, style: AppTextStyles.small),
            ),
        ],
      );

  Widget _card(_Choice choice) {
    final width = choice.centimetres;
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            title: Text(choice.area.label, style: AppTextStyles.label),
            value: choice.isIncluded,
            onChanged: (value) => setState(() => choice.isIncluded = value!),
          ),
          if (choice.isIncluded) ...[
            Container(
              height: 200,
              color: _document.color,
              padding: const EdgeInsets.all(Gaps.m),
              child: RawImage(image: choice.preview),
            ),
            Padding(
              padding: const EdgeInsets.all(Gaps.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Gaps.s,
                children: [
                  TextField(
                    controller: choice.width,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Print width',
                      suffixText: 'cm',
                      errorText: width == null
                          ? 'Enter a width from 0.5 to 200 cm.'
                          : null,
                      errorMaxLines: 3,
                    ),
                  ),
                  if (width != null) ...[
                    Text(
                      '${_sizeOf(choice, width)}\n${_pixels(choice, width)}',
                      style: AppTextStyles.small,
                    ),
                    for (final warning in _warnings(choice, width))
                      _Warning(warning),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bottom() {
    final count = _included.length;
    final isReady =
        count > 0 && _included.every((choice) => choice.centimetres != null);
    final finished = _finished;
    return Container(
      color: AppColors.card,
      padding: const EdgeInsets.all(Gaps.m),
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: finished != null || !isReady ? null : _save,
        icon: finished != null
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.download_rounded),
        label: Text(
          finished != null
              ? 'Making file ${finished + 1} of ${count + 1}'
              : count == 0
                  ? 'Choose an area'
                  : 'Save ${count + 1} files',
        ),
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.s,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          Expanded(child: Text(text, style: AppTextStyles.small)),
        ],
      );
}
