import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

class CategoryDetailsAppBar {
  const CategoryDetailsAppBar._();

  static const double filterRowHeight = 48;

  static PreferredSizeWidget build({
    required final BuildContext context,
    required final String title,
    required final Widget filterRow,
    final Widget? subtitle,
    final VoidCallback? onTapMap,
    final VoidCallback? onLeadingTap,
  }) {
    return UiUtils.getSimpleAppBar(
      context: context,
      titleSpacing: 4,
      onLeadingTap: onLeadingTap,
      actions: [mapButton(context, onTap: onTapMap)],
      titleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomText(
            title,
            maxLines: 1,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.colors.textPrimary,
          ),
          if (subtitle != null) ...[const CustomSizedBox(height: 4), subtitle],
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(filterRowHeight),
        child: filterRow,
      ),
    );
  }

  static Widget mapButton(
    final BuildContext context, {
    final VoidCallback? onTap,
  }) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 16),
    child: CustomInkWellContainer(
      borderRadius: BorderRadius.circular(8),
      onTap:
          onTap ??
          () {
            UiUtils.showMessage(
              context,
              'comingsoon'.translate(context: context),
              ToastificationType.info,
            );
          },
      child: CustomContainer(
        color: context.colors.backgroundSecondary,
        border: Border.all(color: context.colors.borderDefault),
        borderRadius: 8,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            CustomSvgPicture(
              avoideResponsive: true,
              svgImage: AppAssets.mapTrifold,
              height: 18,
              width: 18,
              color: context.colors.iconPrimary,
            ),
            CustomText(
              'map'.translate(context: context),
              fontSize: 14,
              color: context.colors.textPrimary,
            ),
          ],
        ),
      ),
    ),
  );
}

class CategoryQuickFilterChip extends StatelessWidget {
  const CategoryQuickFilterChip({
    required this.label,
    this.icon,
    this.onTap,
    this.isSelected = false,
    super.key,
  });

  final String? icon;
  final String label;
  final VoidCallback? onTap;
  final bool isSelected;

  @override
  Widget build(final BuildContext context) {
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf12),
      onTap: onTap,
      child: CustomContainer(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: isSelected
            ? context.colors.backgroundBrandSubtle
            : context.colors.backgroundSecondary,
        borderRadius: UiUtils.borderRadiusOf12,
        border: isSelected
            ? Border.all(color: context.colors.backgroundBrand, width: 1)
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              CustomSvgPicture(
                avoideResponsive: true,
                svgImage: icon!,
                height: 20,
                width: 20,
                color: isSelected
                    ? context.colors.textBrand
                    : context.colors.textPrimary,
              ),
              const CustomSizedBox(width: 8),
            ],
            CustomText(
              label,
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
              color: isSelected
                  ? context.colors.textBrand
                  : context.colors.textPrimary,
            ),
          ],
        ),
      ),
    );
  }
}

class CategoryQuickFilterRow extends StatelessWidget {
  const CategoryQuickFilterRow({
    required this.chips,
    this.topPadding = 16,
    this.bottomPadding = 16,
    super.key,
  });

  final List<CategoryQuickFilterChip> chips;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(final BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.colors.backgroundPrimary,
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            color: context.colors.overlayHeaderShadow,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
      // The side gutter lives inside the scroller so chips slide under the
      // screen edges instead of being clipped 16px in from both sides.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (int index = 0; index < chips.length; index++) ...[
              if (index != 0) const CustomSizedBox(width: 8),
              chips[index],
            ],
          ],
        ),
      ),
    );
  }
}

class CategorySubCategoryRow extends StatelessWidget {
  const CategorySubCategoryRow({
    required this.subCategories,
    required this.onTapSubCategory,
    this.onTapAll,
    super.key,
    this.selectedSubCategoryId,
  });

  final List<SubCategory> subCategories;
  final void Function(SubCategory subCategory) onTapSubCategory;
  final VoidCallback? onTapAll;
  final String? selectedSubCategoryId;

  static String countLabel(
    final BuildContext context,
    final SubCategory subCategory,
  ) {
    final int count = (subCategory.totalProviders ?? '0').convertToInt();
    if (count == 0) return 'comingsoon'.translate(context: context);
    final String unitKey = count == 1 ? 'provider' : 'providers';
    return '$count ${unitKey.translate(context: context)}';
  }

  @override
  Widget build(final BuildContext context) {
    if (subCategories.isEmpty) return const CustomSizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // Full width so a short row starts at the left instead of being
      // centred by a parent Column.
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onTapAll != null)
                _categoryCard(context, isAll: true, onTap: onTapAll!),
              if (onTapAll != null) const CustomSizedBox(width: 8),
              for (int index = 0; index < subCategories.length; index++) ...[
                if (index != 0) const CustomSizedBox(width: 8),
                _categoryCard(
                  context,
                  subCategory: subCategories[index],
                  onTap: () => onTapSubCategory(subCategories[index]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryCard(
    BuildContext context, {
    required VoidCallback onTap,
    bool isAll = false,
    SubCategory? subCategory,
  }) {
    final selected = isAll
        ? selectedSubCategoryId == null
        : subCategory?.id == selectedSubCategoryId;
    const double cardWidth = 82;
    const double cardHeight = 96;
    const double imageHeight = 58;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: cardWidth,
        height: cardHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: selected
              ? context.colors.backgroundBrandSubtle
              : context.colors.backgroundPrimary,
          borderRadius: BorderRadius.circular(14),
        ),
        // Drawn over the image: a border in `decoration` insets the image,
        // so its corners no longer line up with the card's.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? context.colors.backgroundBrand
                : context.colors.borderMuted,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: isAll
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isAll)
              Center(
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(
                      2,
                      (_) => Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                          2,
                          (_) => Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: context.colors.textBrand,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              // Fills the card edge to edge; the card clips the corners, so
              // the loading shimmer and the loaded image share one box.
              SizedBox(
                height: imageHeight,
                child: CustomCachedNetworkImage(
                  networkImageUrl: subCategory?.categoryImage ?? '',
                  height: imageHeight,
                  width: cardWidth,
                  avoideResponsive: true,
                  fit: BoxFit.cover,
                  defaultColourFilter: false,
                ),
              ),
            if (isAll) const SizedBox(height: 4) else const SizedBox(height: 2),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  // Shrink-wrap on "All" so icon + label centre as a group.
                  heightFactor: isAll ? 1 : null,
                  child: CustomText(
                    isAll
                        ? 'all'.translate(context: context)
                        : subCategory?.name ?? '',
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? context.colors.textBrand
                        : context.colors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
