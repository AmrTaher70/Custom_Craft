// Makes the designs that the search for similar products is measured with, in
// the real studio, and hands over what the app would send to the search.
// See README.md.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:custom_craft/core/color_names.dart';
import 'package:custom_craft/core/text_fonts.dart';
import 'package:custom_craft/features/saved_design/design_subject.dart';
import 'package:custom_craft/features/shopping/design_look.dart';
import 'package:custom_craft/features/shopping/similar_search.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/library/library.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/studio/render/lazy_renderer.dart';
import 'package:custom_craft/studio/surface/background_remover.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class Case {
  const Case(this.id, this.product, this.color, this.make);

  final String id;
  final String product;
  final Color color;
  final Future<void> Function(Maker maker) make;
}

const _black = Color(0xff111111);
const _white = Color(0xffffffff);

final cases = [
  Case('minimal', 'tshirt', _white, (m) => m.icon('mountain', _black, 0.13)),
  Case('illustrated', 'tshirt', _white, (m) => m.photo('fox', 0.28)),
  Case('vintage', 'hoodie', _black, (m) async {
    await m.photo('dragon', 0.27);
    await m.text('TOKYO', 'Rubik Moonrocks', const Color(0xffe0352f), 0.24,
        down: 0.17);
  }),
  Case(
    'typography',
    'sweatshirt',
    const Color(0xffe8dcc4),
    (m) => m.text('GOOD THINGS\nTAKE TIME', 'Merriweather', _black, 0.27),
  ),
  Case('floral', 'tshirt', _white, (m) => m.photo('floral', 0.28)),
  Case('geometric', 'bag', const Color(0xfff3ead9), (m) async {
    await m.icon('sparkle', const Color(0xff1d3a8a), 0.05);
    m.repeat(const Repeat(columns: 5, rows: 6, gap: 0.25, isShifted: true));
  }),
  Case('multicolor', 'tshirt', _black, (m) => m.photo('splash', 0.3)),
  // What the owner saw go wrong.
  Case('heart', 'tshirt', _white,
      (m) => m.icon('heart-suit', const Color(0xff24505c), 0.12)),
  // Kept aside until the limit was chosen, to see whether it holds.
  Case('cat', 'tshirt_women', _white, (m) => m.photo('cat', 0.2)),
  Case('surf', 'tshirt', const Color(0xfff3ead9), (m) => m.photo('surf', 0.27)),
  Case('skull', 'hoodie', _black, (m) => m.photo('skull', 0.27)),
  Case('slogan', 'tshirt', _black,
      (m) => m.text('NO PAIN\nNO GAIN', 'Anton', _white, 0.27)),
  // Made after the limits were set. Nothing was changed for them.
  Case('bicycle', 'tshirt', _white, (m) => m.icon('bicycle', _black, 0.2)),
  Case('jellyfish', 'hoodie', const Color(0xff1E2A44),
      (m) => m.photo('jellyfish', 0.26)),
  Case('motorcycle', 'tshirt', _black, (m) => m.photo('motorcycle', 0.28)),
  Case('coffee', 'bag', _white,
      (m) => m.text('But first,\ncoffee', 'Pacifico', _black, 0.24)),
  Case('sunflower', 'tshirt_women', _white, (m) => m.photo('sunflower', 0.24)),
  Case('stripes', 'tshirt', _white, (m) => m.photo('bauhaus', 0.27)),
  Case('parrot', 'tshirt', _white, (m) => m.photo('parrot', 0.27)),
];

class Maker {
  Maker(this.studio);

  final StudioController studio;

  void _add(ElementContent content, double width, [double down = 0]) {
    final anchor = studio.anchorForNew(width);
    studio.model.add(
      content,
      down == 0
          ? anchor
          : studio.garment.nearest(anchor, anchor.axes.$2.scaled(-down)),
      width,
    );
  }

  Future<void> icon(String name, Color color, double width) async {
    final library = await Library.load();
    final item = library.categories.values
        .expand((items) => items)
        .firstWhere((item) => item.id.endsWith(':$name'));
    _add(PictureContent(type: item.type, asset: item.id, color: color), width);
  }

  Future<void> text(String text, String font, Color color, double width,
      {double down = 0}) async {
    await TextFonts.load(font, text);
    _add(TextContent(text: text, font: font, color: color), width, down);
  }

  /// As in the app, with its plain background removed.
  Future<void> photo(String name, double width) async {
    final bytes =
        (await http.get(Uri.base.resolve('/art/$name.jpg'))).bodyBytes;
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    final pixels = (await image.toByteData())!.buffer.asUint8List();
    final cut = BackgroundRemover(pixels, image.width, image.height)
        .remove(tolerance: 0.12);
    final buffer = await ui.ImmutableBuffer.fromUint8List(cut);
    final drawn = await (await ui.ImageDescriptor.raw(
      buffer,
      width: image.width,
      height: image.height,
      pixelFormat: ui.PixelFormat.rgba8888,
    ).instantiateCodec())
        .getNextFrame();
    final png = await drawn.image.toByteData(format: ui.ImageByteFormat.png);
    _add(studio.model.addImage(png!.buffer.asUint8List()), width);
  }

  void repeat(Repeat repeat) {
    final element = studio.model.design.elements.last;
    studio.model.update(
      element.copyWith(effects: element.effects.copyWith(repeat: () => repeat)),
    );
  }
}

void main() => runApp(const MaterialApp(home: _Page()));

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  StudioController? _studio;
  String _status = 'Starting';

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final catalog = await Catalog.shared();
    // ?only=cat,surf makes just these.
    final only = Uri.base.queryParameters['only']?.split(',');
    for (final one in cases) {
      if (only?.contains(one.id) == false) continue;
      try {
        final product = catalog.product(one.product);
        final model = StudioModel()..start(product);
        model.setColor(one.color);
        final studio = StudioController(
          model: model,
          renderer: LazyRenderer(),
          loadCatalog: Catalog.shared,
        );
        setState(() {
          _studio = studio;
          _status = one.id;
        });
        await studio.load();
        if (studio.error != null) throw studio.error!;
        await one.make(Maker(studio));
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final picture = await studio.takePicture();
        final subject = DesignSubject(
          image: picture,
          product: product,
          color: one.color,
          document: model.design,
          loadPhotos: () async => model.images,
        );
        final look = await DesignLook.of(subject);
        await _send('${one.id}-picture.png', picture);
        await _send('${one.id}-whole.png', look.whole);
        if (look.artwork != null) {
          await _send('${one.id}-artwork.png', look.artwork!);
        }
        await _send(
          '${one.id}.json',
          utf8.encode(jsonEncode({
            'colors': look.forShops(subject).colors,
            'product': product.shopping.words,
            'titles': product.shopping.titles,
            'gender': product.shopping.gender,
            'color': colorName(one.color),
          })),
        );
        if (Uri.base.queryParameters['server'] case final server?) {
          await _send('${one.id}-found.json', await _search(subject, server));
        }
        setState(() => _studio = null);
      } catch (error, stack) {
        await _send('${one.id}-error.txt', utf8.encode('$error\n$stack'));
      }
    }
    setState(() => _status = 'Done');
    await _send('done.txt', utf8.encode('done'));
  }

  /// What the app itself would show, with the real search behind it.
  Future<List<int>> _search(DesignSubject subject, String server) async {
    final search = SimilarSearch(
      shops: ShopSearch(baseUrl: server),
      design: subject,
      loadPhotos: (_) async {},
    );
    const place = UserPlace(
      countryCode: 'EG',
      countryName: 'Egypt',
      currency: 'EGP',
      city: 'Cairo',
    );
    await search.begin(place);
    final strong = search.items;
    if (search.hasLooser) await search.broaden(place);
    final result = {
      'problem': search.problem,
      'look': search.look?.json,
      'compared': search.compared,
      for (final (name, items) in [
        ('strong', strong),
        ('loose', search.items.skip(strong.length)),
      ])
        name: [
          for (final item in items)
            {
              'id': item.id,
              'title': item.title,
              'picture': item.picture,
              'fit': search.matchOf(item)?.fit,
              'reasons': search.matchOf(item)?.reasons,
            },
        ],
    };
    search.dispose();
    return utf8.encode(jsonEncode(result));
  }

  Future<void> _send(String name, List<int> bytes) =>
      http.post(Uri.base.resolve('/out/$name'), body: bytes);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_status)),
        body: _studio?.renderer.build(context),
      );
}
