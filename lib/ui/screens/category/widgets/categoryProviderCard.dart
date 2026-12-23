import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/homeScreen/widgets/homeHeader.dart'
    show homeText;
import 'package:flutter/material.dart';

/// Review count for the card: 987 -> "987", 1200 -> "1.2K", 15000 -> "15K".
String compactReviewCount(final int count) {
  if (count < 1000) return '$count';
  // Round down, so 1999 never reads as more reviews than there are.
  final int tenths = count ~/ 100;
  if (count >= 10000 || tenths % 10 == 0) return '${count ~/ 1000}K';
  return '${tenths ~/ 10}.${tenths % 10}K';
}

/// Provider card of the category page: logo, rating, distance, services, when
/// the provider can come, starting price and a Book / Schedule button.
class CategoryProviderCard extends StatelessWidget {
  const CategoryProviderCard({
    required this.provider,
    super.key,
    this.categoryId,
    this.categoryName,
    this.onTap,
  });

  final Providers provider;

  /// The provider page then shows only this category's services.
  final String? categoryId;
  final String? categoryName;

  /// Replaces opening the provider page.
  final VoidCallback? onTap;

  bool get _isInstant =>
      provider.bookingAvailability?.mode == BookingMode.instant;

  bool get _isNextAvailable =>
      provider.bookingAvailability?.isNextAvailable ?? false;

  bool get _isClosed => provider.bookingAvailability?.isClosed ?? false;

  /// Can be booked as chosen: now, or at the picked date and time.
  bool get _isAvailable =>
      provider.bookingAvailability != null && !_isNextAvailable;

  /// Green: available; orange: busy; gray: closed.
  Color _statusColor(final BuildContext context) => _isClosed
      ? context.colors.textSecondary
      : _isNextAvailable
      ? context.colors.textWarning
      : context.colors.textSuccess;

  Color _statusBackground(final BuildContext context) => _isClosed
      ? context.colors.backgroundTertiary
      : _isNextAvailable
      ? context.colors.backgroundWarningSubtle
      : context.colors.backgroundSuccessSubtle;

  /// Small phones: smaller logo and name, so the tag and time still fit.
  bool _isNarrow(final BuildContext context) =>
      MediaQuery.sizeOf(context).width < 350;

  void _open(final BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    Navigator.pushNamed(
      context,
      providerRoute,
      arguments: {
        'providers': provider,
        'providerId': provider.providerId,
        if (categoryId != null && categoryId!.isNotEmpty) ...{
          'categoryId': categoryId,
          'categoryName': categoryName,
        },
      },
    );
  }

  @override
  Widget build(final BuildContext context) {
    // Available now needs no time line: the green tag already says it.
    final String? availability = _isInstant
        ? null
        : ProviderCard.availabilityText(context, provider, withEmoji: false);
    final Widget? badge = _statusBadge(context);
    return CustomContainer(
      color: context.colors.backgroundPrimary,
      borderRadius: UiUtils.borderRadiusOf12,
      clipBehavior: Clip.antiAlias,
      border: Border.all(
        color: _isAvailable
            ? context.colors.borderSuccess.withValues(alpha: 0.4)
            : context.colors.borderDefault,
      ),
      child: CustomInkWellContainer(
        borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf12),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            spacing: 14,
            children: [
              _logo(context),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 9,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: CustomText(
                            provider.translatedCompanyName ?? '',
                            maxLines: 2,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            fontSize: _isNarrow(context) ? 15 : 16,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        ?badge,
                        BookMarkIcon(providerData: provider),
                      ],
                    ),
                    _stats(context),
                    if (availability != null)
                      _availabilityLine(context, availability),
                    _footer(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Logo with the verified tick on its corner, leaving the name full width.
  Widget _logo(final BuildContext context) {
    final double size = _isNarrow(context) ? 48 : 58;
    return Stack(
      children: [
        Container(
          width: size,
          height: size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.colors.backgroundPrimary,
          ),
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.borderMuted),
          ),
          child: CustomCachedNetworkImage(
            networkImageUrl: provider.image ?? '',
            height: size,
            width: size,
            fit: BoxFit.cover,
            avoideResponsive: true,
          ),
        ),
        if (provider.isVerified == true)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.colors.backgroundPrimary,
              ),
              child: CustomSvgPicture(
                avoideResponsive: true,
                svgImage: AppAssets.verified,
                height: 18,
                width: 18,
                color: context.colors.iconBrand,
              ),
            ),
          ),
      ],
    );
  }

  /// Available / Busy / Closed; nothing when the server did not say which.
  Widget? _statusBadge(final BuildContext context) {
    final ProviderBookingAvailability? a = provider.bookingAvailability;
    if (a == null || (a.isNextAvailable && !a.isBusy && !a.isClosed)) {
      return null;
    }
    final Color color = _statusColor(context);
    return CustomContainer(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      color: _statusBackground(context),
      borderRadius: 20,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          CustomText(
            a.isClosed
                ? homeText(context, 'closed', 'Closed')
                : a.isBusy
                ? homeText(context, 'busyBadge', 'Busy')
                : homeText(context, 'availableBadge', 'Available'),
            maxLines: 1,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ],
      ),
    );
  }

  /// ★ 4.8 (1.2K) | 28 km | 7 services; shrinks instead of being cut.
  Widget _stats(final BuildContext context) {
    final double rating = double.tryParse(provider.ratings ?? '0') ?? 0;
    final int reviews = int.tryParse(provider.numberOfRatings ?? '0') ?? 0;
    final int services = int.tryParse(provider.totalServices ?? '0') ?? 0;
    final int distance = double.tryParse(provider.distance ?? '0')?.ceil() ?? 0;

    Widget text(final String value, {final bool strong = false}) => CustomText(
      value,
      maxLines: 1,
      fontSize: 13,
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      color: strong ? context.colors.textPrimary : context.colors.textSecondary,
    );
    Widget icon(final String asset, final Color color) => CustomSvgPicture(
      avoideResponsive: true,
      svgImage: asset,
      height: 17,
      width: 17,
      color: color,
    );
    final Widget divider = Container(
      height: 12,
      width: 1,
      color: context.colors.borderDefault,
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          icon(AppAssets.icStar, context.colors.iconWarning),
          if (rating > 0) ...[
            text(rating.toStringAsFixed(1), strong: true),
            if (reviews > 0) text('(${compactReviewCount(reviews)})'),
          ] else
            // No reviews yet: "0.0" would read as a bad score.
            text(homeText(context, 'newProviderLbl', 'New'), strong: true),
          divider,
          icon(AppAssets.mapPinArea, context.colors.iconSecondary),
          text(
            '$distance ${homeText(context, context.read<SystemSettingCubit>().systemDistanceUnit.toLowerCase(), context.read<SystemSettingCubit>().systemDistanceUnit)}',
          ),
          divider,
          icon(AppAssets.service, context.colors.iconSecondary),
          text(
            '$services ${services == 1 ? homeText(context, 'serviceCountOne', 'service') : homeText(context, 'serviceCountMany', 'services')}',
          ),
        ],
      ),
    );
  }

  Widget _availabilityLine(final BuildContext context, final String label) {
    final Color color = _statusColor(context);
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      color: _statusBackground(context),
      borderRadius: 6,
      child: Row(
        spacing: 6,
        children: [
          Icon(
            _isNextAvailable && !_isClosed
                ? Icons.schedule_rounded
                : Icons.calendar_month_outlined,
            size: 14,
            color: color,
          ),
          Expanded(
            child: CustomText(
              label,
              maxLines: 1,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(final BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              CustomText(
                homeText(context, 'priceFromLbl', 'From'),
                maxLines: 1,
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
              CustomText(
                (provider.startingPrice ?? '0').countryPriceFormat(context),
                maxLines: 1,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.colors.textBrand,
              ),
            ],
          ),
        ),
      ),
      _button(context),
    ],
  );

  /// Filled "Book Now" when available, outlined "Schedule Now" otherwise.
  Widget _button(final BuildContext context) {
    final Color color = _isAvailable ? Colors.white : context.colors.textBrand;
    return CustomInkWellContainer(
      borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf8),
      onTap: () => _open(context),
      child: Container(
        height: 36,
        constraints: const BoxConstraints(minWidth: 128),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _isAvailable ? context.colors.backgroundBrand : null,
          borderRadius: BorderRadius.circular(UiUtils.borderRadiusOf8),
          border: Border.all(color: context.colors.backgroundBrand),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            if (!_isAvailable)
              Icon(Icons.calendar_month_outlined, size: 16, color: color),
            CustomText(
              _isAvailable
                  ? homeText(context, 'bookNow', 'Book Now')
                  : homeText(context, 'scheduleNowLbl', 'Schedule Now'),
              maxLines: 1,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}
