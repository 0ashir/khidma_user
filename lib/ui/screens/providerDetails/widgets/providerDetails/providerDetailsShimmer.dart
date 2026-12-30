import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Loading placeholder shaped like the provider page: top bar with logo and
/// name, tabs, filter pills, the Categories row, a category bar and service
/// cards.
class ProviderDetailsShimmer extends StatelessWidget {
  const ProviderDetailsShimmer({required this.tabCount, super.key});

  final int tabCount;

  Widget _bar(final double? w, final double h, [final double r = 6]) =>
      CustomShimmerLoadingContainer(width: w, height: h, borderRadius: r);

  Widget _serviceCard(final BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: context.colors.backgroundPrimary,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.colors.borderMuted),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bar(96, 96, 10),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _bar(140, 14),
              const SizedBox(height: 6),
              _bar(180, 10),
              const SizedBox(height: 8),
              _bar(120, 10),
              const SizedBox(height: 12),
              Row(children: [_bar(70, 16), const Spacer(), _bar(64, 30, 100)]),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(final BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top bar: back, logo, name + rating, actions.
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _bar(24, 24, 12),
                  const SizedBox(width: 12),
                  _bar(44, 44, 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(130, 16),
                        const SizedBox(height: 6),
                        _bar(90, 11),
                      ],
                    ),
                  ),
                  _bar(24, 24, 12),
                  const SizedBox(width: 12),
                  _bar(24, 24, 12),
                ],
              ),
            ),
          ),
          // Tabs.
          SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: List.generate(
                  tabCount,
                  (final int i) => Expanded(child: Center(child: _bar(56, 14))),
                ),
              ),
            ),
          ),
          Container(height: 1, color: context.colors.borderMuted),
          // Filter pills.
          SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final w in const [70.0, 100.0, 96.0, 90.0])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: _bar(w, 34, 100),
                    ),
                ],
              ),
            ),
          ),
          // "Categories" + View All, then the category cards.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [_bar(110, 18), const Spacer(), _bar(60, 12)]),
          ),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, _) => _bar(74, 86, 14),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              spacing: 8,
              children: [
                _bar(double.infinity, 44, 12),
                for (int i = 0; i < 3; i++) _serviceCard(context),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
