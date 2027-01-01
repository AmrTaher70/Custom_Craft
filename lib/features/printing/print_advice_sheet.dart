import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/printing/print_advice.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:custom_craft/widgets/app_bars.dart';
import 'package:flutter/material.dart';

/// Compares the ways of printing for [design].
Future<void> showPrintAdvice(
  BuildContext context,
  DesignDocument design,
  Product product,
) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.88,
        child: _Advice(design: design, product: product),
      ),
    );

class _Advice extends StatefulWidget {
  const _Advice({required this.design, required this.product});

  final DesignDocument design;
  final Product product;

  @override
  State<_Advice> createState() => _AdviceState();
}

class _AdviceState extends State<_Advice> {
  Amount _amount = Amount.few;

  @override
  Widget build(BuildContext context) {
    final advice = adviseOn(widget.design, widget.product, _amount);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ToolAppBar(title: 'Ways of printing'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gaps.m, Gaps.s, Gaps.m, Gaps.l),
        children: [
          const Text('How many do you need?', style: AppTextStyles.label),
          const SizedBox(height: Gaps.s),
          Wrap(
            spacing: Gaps.s,
            runSpacing: Gaps.s,
            children: [
              for (final amount in Amount.values)
                ChoiceChip(
                  label: Text(amount.label),
                  selected: amount == _amount,
                  onSelected: (_) => setState(() => _amount = amount),
                ),
            ],
          ),
          for (final (fit, title) in const [
            (Fit.good, 'May suit your design'),
            (Fit.possible, 'Possible'),
            (Fit.poor, 'Less suitable'),
          ])
            if (advice.any((one) => one.fit == fit)) ...[
              const SizedBox(height: Gaps.l),
              Semantics(
                header: true,
                child: Text(title, style: AppTextStyles.sectionTitle),
              ),
              for (final one in advice)
                if (one.fit == fit)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(one.method.label, style: AppTextStyles.label),
                        Text('${one.method.note}. ${one.reason}',
                            style: AppTextStyles.small),
                      ],
                    ),
                  ),
            ],
          const SizedBox(height: Gaps.l),
          const Text(
            'These are general suggestions from your design, its fabric look '
            'and the amount. Each shop works differently, so let the print '
            'shop confirm the way of printing and the result.',
            style: AppTextStyles.small,
          ),
        ],
      ),
    );
  }
}
