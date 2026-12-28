import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/features/product/entrance_picture.dart';
import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/studio_camera.dart';
import 'package:custom_craft/studio/ui/product_options.dart';
import 'package:custom_craft/studio/ui/studio_controller.dart';
import 'package:custom_craft/studio/ui/studio_loader.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/studio/ui/studio_viewport.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// A 3D product and its options, before the design starts.
class ProductPage extends StatefulWidget implements WidePage {
  const ProductPage({super.key, required this.studioId});

  final String studioId;

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage>
    with SingleTickerProviderStateMixin {
  static const _wide = 760.0;

  /// Holds what is chosen here. The design that is open in the studio stays as
  /// it is until a new one starts.
  final _model = StudioModel();
  late final StudioController _studio;

  /// Turns the product in when it appears, to show that it can be turned.
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..addListener(_turn);
    _studio = StudioController(
      model: _model,
      renderer: context.read<ProductRenderer Function()>()(),
      loadCatalog: () async {
        final catalog = await Catalog.shared();
        _model.start(catalog.product(widget.studioId));
        return catalog;
      },
    );
    _turn();
    _studio.load().then((_) {
      if (!mounted || !_studio.isReady) return;
      _entrance.forward();
      _studio.prepareStyles();
    });
  }

  void _turn() => _studio.camera = StudioCamera(
        yaw: StudioCamera.entrance.yaw +
            1.25 * Curves.easeOutCubic.transform(_entrance.value),
      );

  @override
  void dispose() {
    _entrance.dispose();
    _studio.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await mayReplaceDesign(context) || !mounted) return;
    context.read<StudioModel>().start(_studio.product, options: _model.design);
    replacePage(context, const StudioScreen());
  }

  @override
  Widget build(BuildContext context) {
    final product = Product.inStudio(widget.studioId);
    return Scaffold(
      appBar: PageAppBar(title: product.name, leading: const AppBackButton()),
      body: StudioLoader(
        studio: _studio,
        onFlatEditor: () {
          Navigator.pop(context);
          openFlatEditor(context, product);
        },
        whileLoading: _content(isReady: false),
        child: _content(isReady: true),
      ),
    );
  }

  Widget _content({required bool isReady}) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final isWide = constraints.maxWidth >= _wide;
        final preview = Stack(
          children: [
            const Positioned.fill(child: StudioBackdrop()),
            // Stays below the model, which needs a moment for its first frame.
            Positioned.fill(child: _entrancePicture()),
            if (isReady)
              Positioned.fill(
                child: Listener(
                  onPointerDown: (_) => _entrance.stop(),
                  child: StudioViewport(studio: _studio),
                ),
              ),
          ],
        );
        return Flex(
          direction: isWide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isWide)
              Expanded(child: preview)
            else
              SizedBox(
                height: constraints.maxHeight * 0.44,
                child: preview,
              ),
            if (isWide)
              SizedBox(width: 436, child: _options())
            else
              Expanded(child: _options()),
          ],
        );
      },
    );
  }

  /// Seen until the model starts to turn.
  Widget _entrancePicture() {
    return ListenableBuilder(
      listenable: Listenable.merge([_entrance, _studio.model]),
      builder: (_, __) => _entrance.isDismissed
          ? EntrancePicture(style: _studio.product.style(_studio.chosenStyle))
          : const SizedBox.expand(),
    );
  }

  Widget _options() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, Gaps.s, 20, Gaps.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StyleOptions(studio: _studio),
                ColorOptions(studio: _studio),
                FabricOptions(studio: _studio),
                SizeOptions(studio: _studio),
                const SizedBox(height: Gaps.s),
                const Text(
                  'You can change all of this later, without losing your design.',
                  style: AppTextStyles.small,
                ),
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.card,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _start,
                  child: const Text('Start designing'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
