import 'package:custom_craft/core/assets.dart';
import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/account/profile_screen.dart';
import 'package:custom_craft/features/home/design_card.dart';
import 'package:custom_craft/features/home/guest_designs.dart';
import 'package:custom_craft/features/home/my_designs_screen.dart';
import 'package:custom_craft/features/home/open_design.dart';
import 'package:custom_craft/features/product/product_grid.dart';
import 'package:custom_craft/features/product/product_screen.dart';
import 'package:custom_craft/models/product.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/ui/studio_screen.dart';
import 'package:custom_craft/widgets/app_card.dart';
import 'package:custom_craft/widgets/home_navigation.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/wide_content.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Where everything starts: a new design, the last one, or a product.
class HomeScreen extends StatelessWidget implements WidePage {
  const HomeScreen({super.key});

  static const _wide = 760.0;
  static const _recent = 8;

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedDesignsModel>();
    final isWide = MediaQuery.sizeOf(context).width >= _wide;
    final newestFirst = saved.designs.reversed.toList();
    return Scaffold(
      bottomNavigationBar:
          isWide ? null : const HomeNavigationBar(current: HomeTab.home),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: isWide ? null : const NewDesignButton(),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 56),
          children: [
            WideContent(child: _Header(isWide: isWide)),
            WideContent(child: _Welcome(isWide: isWide)),
            if (saved.isLoading)
              const Padding(
                padding: EdgeInsets.all(Gaps.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              const WideContent(child: GuestDesigns()),
              _Continue(designs: newestFirst),
              // Newcomers see the products right away.
              if (newestFirst.isNotEmpty) ...[
                _SectionTitle(
                  title: 'My designs',
                  action: 'See all',
                  onAction: () => openPage(context, const MyDesignsScreen()),
                ),
                WideContent(
                  isPadded: false,
                  child: SizedBox(
                    height: 212,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(horizontal: Gaps.m),
                      itemCount: newestFirst.take(_recent).length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => SizedBox(
                        width: 160,
                        child: DesignCard(design: newestFirst[i]),
                      ),
                    ),
                  ),
                ),
              ],
            ],
            const _SectionTitle(title: 'Products'),
            const ProductGrid(),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          Image.asset(AssetsData.logo, height: 34, excludeFromSemantics: true),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Custom Craft', style: AppTextStyles.pageTitle),
          ),
          if (isWide)
            TextButton.icon(
              onPressed: () => openPage(context, const ProfileScreen()),
              icon: const Icon(Icons.person_outline_rounded),
              label: const Text('Profile'),
            ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final name = context.watch<Session>().userName;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: AppColors.ink,
        child: ConstrainedBox(
          // Taller when the text needs more lines.
          constraints: BoxConstraints(
            minWidth: double.infinity,
            minHeight: isWide ? 300 : 216,
          ),
          child: Stack(
            children: [
              // The circle of the opening screens, behind the product.
              Positioned(
                right: isWide ? 40 : -56,
                top: isWide ? -40 : -8,
                child: Container(
                  width: isWide ? 380 : 240,
                  height: isWide ? 380 : 240,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Positioned(
                right: isWide ? 90 : -24,
                top: isWide ? 16 : 20,
                bottom: isWide ? 8 : 20,
                child: Image.asset(
                  Product.inStudio('hoodie').picture,
                  excludeFromSemantics: true,
                ),
              ),
              Padding(
                padding: EdgeInsets.all(isWide ? 40 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name == null ? 'Welcome' : 'Welcome, $name',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            color: AppColors.mint,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints:
                              BoxConstraints(maxWidth: isWide ? 420 : 190),
                          child: Text(
                            'What will you make today?',
                            style: AppTextStyles.headline.copyWith(
                              fontSize: isWide ? 44 : 28,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isWide ? 56 : 28),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.ink,
                        ),
                        onPressed: () =>
                            openPage(context, const ProductScreen()),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create new design'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The work that is still open in the studio, or else the last saved design.
class _Continue extends StatelessWidget {
  const _Continue({required this.designs});

  final List<SavedDesign> designs;

  @override
  Widget build(BuildContext context) {
    final studio = context.watch<StudioModel>();
    final last = designs.where((design) => design.project != null).firstOrNull;
    if (studio.hasUnsavedWork) {
      final product = Product.inStudio(studio.design.productId);
      return _card(
        picture: Image.asset(product.picture),
        title: product.name,
        note: 'Not saved yet',
        onTap: () => openPage(context, const StudioScreen()),
      );
    }
    if (last == null) return const SizedBox.shrink();
    return _card(
      picture: DesignPicture(design: last),
      title: last.name,
      note: 'Edited ${timeAgo(last.editedAt)}',
      onTap: () => continueDesign(context, last),
    );
  }

  Widget _card({
    required Widget picture,
    required String title,
    required String note,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.m),
      child: WideContent(
        child: AppCard(
          onTap: onTap,
          child: SizedBox(
            height: 92,
            child: Row(
              children: [
                Container(
                  width: 92,
                  height: 92,
                  color: AppColors.stage,
                  padding: const EdgeInsets.all(6),
                  child: picture,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Continue your design',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label,
                      ),
                      Text(
                        '$title · $note',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.small,
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return WideContent(
      child: Padding(
        padding: const EdgeInsets.only(top: Gaps.l, bottom: Gaps.s),
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: Text(title, style: AppTextStyles.sectionTitle),
              ),
              if (action != null)
                TextButton(onPressed: onAction, child: Text(action!)),
            ],
          ),
        ),
      ),
    );
  }
}
