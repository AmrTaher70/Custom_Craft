import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/design_menu.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/models/design_sync.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/home_navigation.dart';
import 'package:custom_craft/widgets/name_dialog.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum DesignOrder {
  edited('Last edited'),
  created('Newest'),
  oldest('Oldest'),
  name('Name');

  const DesignOrder(this.label);

  final String label;

  int compare(SavedDesign a, SavedDesign b) => switch (this) {
        edited => b.editedAt.compareTo(a.editedAt),
        created => b.createdAt.compareTo(a.createdAt),
        oldest => a.createdAt.compareTo(b.createdAt),
        name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      };
}

/// Everything the user has saved, to search, sort and tidy up.
class MyDesignsScreen extends StatefulWidget implements WidePage {
  const MyDesignsScreen({super.key});

  @override
  State<MyDesignsScreen> createState() => _MyDesignsScreenState();
}

class _MyDesignsScreenState extends State<MyDesignsScreen> {
  final _search = TextEditingController();
  DesignOrder _order = DesignOrder.edited;

  /// Only designs in this folder and of this product, if not null.
  String? _folder;
  Product? _product;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(SavedDesign design) {
    if (_folder != null && design.folder != _folder) return false;
    if (_product != null && design.product != _product) return false;
    // Finds a design by its name, product, folder and the words on it.
    final text = [
      design.name,
      design.product?.name,
      design.folder,
      for (final element in design.project?.elements ?? const []) element.name,
    ].nonNulls.join(' ').toLowerCase();
    final words = _search.text.toLowerCase().split(' ');
    return words.every(text.contains);
  }

  Future<void> _newFolder(SavedDesignsModel saved) async {
    final name = await askName(context, title: 'New folder', action: 'Create');
    if (name == null) return;
    await saved.addFolder(name);
    if (mounted) setState(() => _folder = name);
  }

  Future<void> _renameFolder(SavedDesignsModel saved, String folder) async {
    final name = await askName(
      context,
      title: 'Rename folder',
      action: 'Rename',
      name: folder,
    );
    if (name == null) return;
    if (mounted) setState(() => _folder = name);
    await saved.renameFolder(folder, name);
  }

  Future<void> _deleteFolder(SavedDesignsModel saved, String folder) async {
    final isSure = await askToDelete(
      context,
      title: 'Delete the folder “$folder”?',
      note: 'The designs in it are kept.',
    );
    if (!isSure) return;
    if (mounted) setState(() => _folder = null);
    if (!await saved.removeFolder(folder) && mounted) {
      showMessage(context, 'This could not be stored on your device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedDesignsModel>();
    final sync = context.watch<DesignSync>();
    final all = saved.designs;
    // From elsewhere, the folder may have been removed.
    if (!saved.folders.contains(_folder)) _folder = null;
    final shown = all.where(_matches).toList()..sort(_order.compare);
    final isEmpty = all.isEmpty && saved.folders.isEmpty;
    return Scaffold(
      appBar: const PageAppBar(title: 'My designs', leading: AppBackButton()),
      floatingActionButton: isEmpty ? null : const NewDesignButton(),
      body: saved.isLoading || isEmpty && sync.isFirst
          ? const Center(child: CircularProgressIndicator())
          : isEmpty
              ? const Center(
                  child: SingleChildScrollView(child: _NoDesigns()),
                )
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: WideContent(child: _tools(all))),
                    SliverToBoxAdapter(
                      child:
                          WideContent(isPadded: false, child: _folders(saved)),
                    ),
                    if (_folder case final folder?)
                      SliverToBoxAdapter(
                        child: WideContent(child: _folderBar(saved, folder)),
                      ),
                    if (shown.isEmpty)
                      SliverToBoxAdapter(child: _nothing())
                    else
                      _grid(shown),
                  ],
                ),
    );
  }

  Widget _tools(List<SavedDesign> all) {
    final products = {
      for (final design in all)
        if (design.product != null) design.product!,
    };
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.s),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear the search',
                          icon: const Icon(Icons.close_rounded, size: 20),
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
              ),
            ),
          ),
          const SizedBox(width: Gaps.s),
          _menu(
            tooltip: 'Filter',
            icon: Icons.filter_list_rounded,
            isOn: _product != null,
            choices: [
              ('All products', _product == null, () => _product = null),
              for (final product in products)
                (
                  product.name,
                  _product == product,
                  () => _product = product,
                ),
            ],
          ),
          _menu(
            tooltip: 'Sort',
            icon: Icons.swap_vert_rounded,
            isOn: _order != DesignOrder.edited,
            choices: [
              for (final order in DesignOrder.values)
                (order.label, _order == order, () => _order = order),
            ],
          ),
        ],
      ),
    );
  }

  Widget _menu({
    required String tooltip,
    required IconData icon,
    required bool isOn,
    required List<(String, bool, VoidCallback)> choices,
  }) =>
      PopupMenuButton<void>(
        // Says what the dot on the icon only shows.
        tooltip: isOn
            ? '$tooltip: ${choices.firstWhere((choice) => choice.$2).$1}'
            : tooltip,
        icon: Badge(
          isLabelVisible: isOn,
          backgroundColor: AppColors.orange,
          child: Icon(icon, color: AppColors.icon),
        ),
        itemBuilder: (_) => [
          for (final (label, isChosen, choose) in choices)
            CheckedPopupMenuItem(
              checked: isChosen,
              onTap: () => setState(choose),
              child: Text(label),
            ),
        ],
      );

  Widget _folders(SavedDesignsModel saved) {
    return SizedBox(
      height: 64,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
        children: [
          for (final folder in [null, ...saved.folders])
            Padding(
              padding: const EdgeInsets.only(right: Gaps.s),
              child: Center(
                child: ChoiceChip(
                  avatar: folder == null
                      ? null
                      : Icon(
                          Icons.folder_outlined,
                          size: 18,
                          color:
                              folder == _folder ? Colors.white : AppColors.icon,
                        ),
                  label: Text(folder ?? 'All'),
                  selected: folder == _folder,
                  onSelected: (_) => setState(() => _folder = folder),
                ),
              ),
            ),
          Center(
            child: ActionChip(
              avatar: const Icon(
                Icons.create_new_folder_outlined,
                size: 18,
                color: AppColors.icon,
              ),
              label: const Text('New folder'),
              onPressed: () => _newFolder(saved),
            ),
          ),
        ],
      ),
    );
  }

  Widget _folderBar(SavedDesignsModel saved, String folder) {
    final count = saved.designs.where((d) => d.folder == folder).length;
    return Row(
      children: [
        Expanded(
          child: Text(
            '$count design${count == 1 ? '' : 's'} in this folder',
            style: AppTextStyles.small,
          ),
        ),
        IconButton(
          tooltip: 'Rename folder',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: () => _renameFolder(saved, folder),
        ),
        IconButton(
          tooltip: 'Delete folder',
          icon: const Icon(Icons.delete_outline_rounded, size: 20),
          onPressed: () => _deleteFolder(saved, folder),
        ),
      ],
    );
  }

  Widget _nothing() {
    final isFiltered = _search.text.isNotEmpty || _product != null;
    return Padding(
      padding: const EdgeInsets.all(Gaps.xl),
      child: Column(
        children: [
          Text(
            isFiltered ? 'Nothing found' : 'This folder is empty',
            style: AppTextStyles.label,
          ),
          const SizedBox(height: 4),
          Text(
            isFiltered
                ? 'Try other words or another product.'
                : 'Use the menu of a design to move it here.',
            textAlign: TextAlign.center,
            style: AppTextStyles.small,
          ),
        ],
      ),
    );
  }

  Widget _grid(List<SavedDesign> designs) => SliverLayoutBuilder(
        builder: (_, constraints) {
          final side = (constraints.crossAxisExtent - WideContent.maxWidth) / 2;
          return SliverPadding(
            padding: EdgeInsets.fromLTRB(
              Gaps.m + (side > 0 ? side : 0),
              Gaps.s,
              Gaps.m + (side > 0 ? side : 0),
              96,
            ),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 230,
                mainAxisExtent: 240,
                mainAxisSpacing: Gaps.m,
                crossAxisSpacing: Gaps.m,
              ),
              itemCount: designs.length,
              itemBuilder: (_, i) => DesignCard(
                key: ValueKey(designs[i].id),
                design: designs[i],
              ),
            ),
          );
        },
      );
}

class _NoDesigns extends StatelessWidget {
  const _NoDesigns();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Gaps.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.brush_outlined, size: 32, color: AppColors.sky),
          const SizedBox(height: Gaps.s),
          const Text('No designs yet', style: AppTextStyles.label),
          const SizedBox(height: 4),
          const Text(
            'What you make is saved here, ready to continue.',
            textAlign: TextAlign.center,
            style: AppTextStyles.small,
          ),
          const SizedBox(height: Gaps.m),
          ElevatedButton(
            onPressed: () => openPage(context, const ProductScreen()),
            child: const Text('Choose a product'),
          ),
        ],
      ),
    );
  }
}
