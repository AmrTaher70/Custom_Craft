import 'package:custom_craft/core/navigation.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/widgets/submit_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Offers the designs that were made on this device before logging in.
class GuestDesigns extends StatefulWidget {
  const GuestDesigns({super.key});

  @override
  State<GuestDesigns> createState() => _GuestDesignsState();
}

class _GuestDesignsState extends State<GuestDesigns> {
  bool _isAdding = false;

  Future<void> _add() async {
    setState(() => _isAdding = true);
    final isComplete =
        await context.read<SavedDesignsModel>().takeGuestDesigns();
    if (!mounted) return;
    setState(() => _isAdding = false);
    if (!isComplete) {
      showMessage(
        context,
        'Some designs could not be added. They are still on this device.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<SavedDesignsModel>();
    final count = saved.guestDesigns.length;
    if (count == 0 || saved.areGuestDesignsHidden) {
      return const SizedBox.shrink();
    }
    final isOne = count == 1;
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.m),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.tint,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Gaps.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isOne
                    ? 'You made a design before logging in'
                    : 'You made $count designs before logging in',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 4),
              Text(
                isOne
                    ? 'Do you want it with your other designs?'
                    : 'Do you want them with your other designs?',
                style: AppTextStyles.small.copyWith(color: AppColors.icon),
              ),
              const SizedBox(height: Gaps.m),
              SubmitButton(
                label: isOne ? 'Add it' : 'Add them',
                isLoading: _isAdding,
                onPressed: _add,
              ),
              TextButton(
                onPressed: _isAdding ? null : saved.hideGuestDesigns,
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
