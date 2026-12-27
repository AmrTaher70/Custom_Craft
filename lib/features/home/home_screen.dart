import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/saved_design/saved_design_screen.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/widgets/app_background.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/home_navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// The user's saved designs.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedDesignsModel>();
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const PageAppBar(title: 'Home'),
        bottomNavigationBar: const HomeNavigationBar(current: HomeTab.home),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: const NewDesignButton(),
        body: saved.isLoading
            ? const Center(child: CircularProgressIndicator())
            : saved.designs.isEmpty
                ? const _NoDesigns()
                : GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                    children: [
                      for (final design in saved.designs.reversed)
                        _DesignCard(design: design),
                    ],
                  ),
      ),
    );
  }
}

class _NoDesigns extends StatelessWidget {
  const _NoDesigns();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Image.asset(AssetsData.homePage),
            const SizedBox(height: 16),
            const Text(
              'No Designs Yet',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            const Text(
              'Click the button below to add your personal touch and '
              'customize your piece with your own taste',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: AppColors.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesignCard extends StatelessWidget {
  const _DesignCard({required this.design});

  final SavedDesign design;

  Future<void> _edit(BuildContext context, SavedDesignsModel saved) async {
    final studio = context.read<StudioModel>();
    final project = design.project!;
    try {
      studio.open(project, await saved.photosOf(design));
    } catch (error) {
      debugPrint('Could not open the design: $error');
      if (context.mounted) {
        showMessage(context, 'This design could not be opened.');
      }
      return;
    }
    if (!context.mounted) return;
    // The studio takes the place of the picture.
    backToHome(context);
    await openPage(
        context, StudioScreen(productId: project.productId, isNew: false));
  }

  Future<void> _delete(BuildContext context) async {
    final designs = context.read<SavedDesignsModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this design?'),
        content: const Text('It can’t be brought back.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await designs.remove(design);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x80FAFAFA),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPage(
          context,
          SavedDesignScreen(
            image: design.image,
            onEdit: design.project == null
                ? null
                : () => _edit(context, context.read<SavedDesignsModel>()),
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Image.memory(design.image, semanticLabel: 'Design'),
              ),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.close_outlined, color: Colors.red),
              onPressed: () => _delete(context),
            ),
          ],
        ),
      ),
    );
  }
}
