import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:custom_craft/widgets/home_navigation.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Everything the user has saved, the newest first.
class MyDesignsScreen extends StatelessWidget implements WidePage {
  const MyDesignsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final designs = context.watch<SavedDesignsModel>().designs;
    return Scaffold(
      appBar: const PageAppBar(title: 'My Designs', leading: AppBackButton()),
      floatingActionButton: designs.isEmpty ? null : const NewDesignButton(),
      body: designs.isEmpty
          ? const Center(child: NoDesigns())
          : ListView(
              padding: const EdgeInsets.only(top: Gaps.s, bottom: 96),
              children: [
                WideContent(
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisExtent: 240,
                      mainAxisSpacing: Gaps.m,
                      crossAxisSpacing: Gaps.m,
                    ),
                    itemCount: designs.length,
                    itemBuilder: (_, i) =>
                        DesignCard(design: designs[designs.length - 1 - i]),
                  ),
                ),
              ],
            ),
    );
  }
}

class NoDesigns extends StatelessWidget {
  const NoDesigns({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(Gaps.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.brush_outlined, size: 32, color: AppColors.sky),
          SizedBox(height: Gaps.s),
          Text('No designs yet', style: AppTextStyles.label),
          SizedBox(height: 4),
          Text(
            'What you save appears here, ready to continue.',
            textAlign: TextAlign.center,
            style: AppTextStyles.small,
          ),
        ],
      ),
    );
  }
}
