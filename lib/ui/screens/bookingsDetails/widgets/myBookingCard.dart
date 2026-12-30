import 'package:e_demand/ui/screens/quickService/quickServiceWidgets.dart';
import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

class MyBookingCard extends StatelessWidget {
  const MyBookingCard({
    super.key,
    required this.booking,
    this.isCustomJobBooking = false,
    this.reserveMoreServicesLine = false,
  });

  final BookingListItem booking;

  /// Whether this card came from the "My Requests" (custom job) tab —
  /// forwarded so booking details knows to pass custom_request_order.
  final bool isCustomJobBooking;

  /// Keeps the "+N more" line's space when this card has none, so cards
  /// sitting side by side on tablet end up the same height.
  final bool reserveMoreServicesLine;

  bool get _isCompleted => booking.status == 'completed';

  bool get _isCancelled => booking.status == 'cancelled';

  void _openDetails(final BuildContext context) {
    Navigator.pushNamed(
      context,
      bookingDetails,
      arguments: {
        "bookingId": booking.id,
        if (isCustomJobBooking) "customRequestOrder": "1",
      },
    );
  }

  void _openChat(final BuildContext context) {
    final provider = booking.provider;
    if (provider == null) return;
    Navigator.pushNamed(
      context,
      chatMessages,
      arguments: {
        "chatUser": ChatUser(
          id: provider.providerId ?? '',
          bookingId: booking.id.toString(),
          bookingStatus: booking.status,
          partnerId: provider.providerId ?? '',
          name: provider.companyName ?? '',
          translatedName: provider.companyName ?? '',
          chatUserType: ChatUserType.providerBooking,
          unReadChats: 0,
          profile: provider.profileImage,
        ),
      },
    );
  }

  static const Map<String, IconData> _statusIcons = {
    'awaiting': Icons.access_time_rounded,
    'confirmed': Icons.check_circle_outline_rounded,
    'on_the_way': Icons.local_shipping_outlined,
    'arrived': Icons.directions_car_filled_rounded,
    'started': Icons.play_circle_outline_rounded,
    'rescheduled': Icons.event_repeat_rounded,
    'booking_ended': Icons.flag_outlined,
    'completed': Icons.task_alt_rounded,
    'cancelled': Icons.cancel_outlined,
  };

  Widget _statusPill(final BuildContext context) {
    final String status = booking.status ?? '';
    final colors = BookingStatusChip.colorsFor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _statusIcons[status] ?? Icons.info_outline_rounded,
            size: 16,
            color: colors.text,
          ),
          const SizedBox(width: 5),
          CustomText(
            BookingStatusChip.labelFor(context, status),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(final BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: context.colors.backgroundBrandSubtle,
          borderRadius: BorderRadius.circular(8),
        ),
        child: CustomText(
          'INV-${booking.id ?? ''}',
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: context.colors.textBrand,
        ),
      ),
      if (booking.quickService != null) ...[
        const SizedBox(width: 8),
        const QsTag(),
      ],
      const Spacer(),
      _statusPill(context),
    ],
  );

  Widget _buildImage(final BuildContext context) {
    final String url = booking.serviceImage ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 64,
        width: 72,
        child: url.isEmpty
            ? ColoredBox(
                color: context.colors.backgroundBrandSubtle,
                child: Icon(
                  booking.quickService != null
                      ? Icons.cleaning_services_rounded
                      : Icons.home_repair_service_rounded,
                  size: 30,
                  color: context.colors.iconBrand,
                ),
              )
            : CustomCachedNetworkImage(
                avoideResponsive: true,
                height: 64,
                width: 72,
                networkImageUrl: url,
                fit: BoxFit.cover,
              ),
      ),
    );
  }

  Widget _dateTime(final BuildContext context, IconData icon, String text) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: context.colors.iconSecondary),
          const SizedBox(width: 4),
          CustomText(
            text,
            fontSize: 12,
            color: context.colors.textSecondary,
          ),
        ],
      );

  Widget _buildServiceDetails(final BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      _buildImage(context),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              booking.serviceName ?? '',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              maxLines: 2,
              color: context.colors.textPrimary,
            ),
            if ((booking.otherServicesCount ?? 0) > 0 ||
                reserveMoreServicesLine)
              Opacity(
                opacity: (booking.otherServicesCount ?? 0) > 0 ? 1 : 0,
                child: CustomText(
                  (booking.otherServicesCount ?? 0) > 0
                      ? '+${booking.otherServicesCount} ${'more'.translate(context: context)}'
                      : ' ',
                  fontSize: 12,
                  color: context.colors.textBrand,
                ),
              ),
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                _dateTime(
                  context,
                  Icons.calendar_today_outlined,
                  booking.startDate?.formatDate() ?? '',
                ),
                Container(
                  width: 1,
                  height: 12,
                  color: context.colors.borderDefault,
                ),
                _dateTime(
                  context,
                  Icons.access_time_rounded,
                  booking.startTime?.localeFormatTime() ?? '',
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      CustomText(
        (booking.finalTotal ?? '0').priceFormat(
          context,
          currencySymbol: booking.currencySymbol,
          decimalPlaces: booking.currencyDecimalPlaces,
        ),
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: context.colors.textBrand,
      ),
    ],
  );

  Widget _buildProviderRow(final BuildContext context) => Row(
    children: [
      SizedBox(
        height: 40,
        width: 40,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: CustomCachedNetworkImage(
            avoideResponsive: true,
            height: 40,
            width: 40,
            networkImageUrl: booking.provider?.profileImage ?? '',
            fit: BoxFit.cover,
          ),
        ),
      ),
      const CustomSizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              'provider'.translate(context: context),
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: context.colors.textSecondary,
            ),
            const CustomSizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: CustomText(
                    booking.provider?.companyName ?? '',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                    color: context.colors.textPrimary,
                  ),
                ),
                if (booking.provider?.isProviderVerified ?? false) ...[
                  const CustomSizedBox(width: 4),
                  CustomSvgPicture(
                    svgImage: AppAssets.verified,
                    height: 16,
                    width: 16,
                    avoideResponsive: true,
                    color: context.colors.iconBrand,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      const CustomSizedBox(width: 8),
      if (_isCompleted)
        if (!isCustomJobBooking && !booking.isCustomJobRequest)
          ReOrderButton(
            bookingId: booking.id ?? '0',
            listBooking: booking,
            isReorderFrom: 'bookingsList',
            cardFrom: 'home',
            compact: true,
          )
        else if (!_isCancelled &&
            (booking.provider?.postBookingAllowed ?? false))
          CustomInkWellContainer(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _openChat(context),
            child: CustomContainer(
              padding: const EdgeInsets.all(8),
              color: context.colors.backgroundBrandSubtle,
              borderRadius: 8,
              child: CustomSvgPicture(
                svgImage: AppAssets.chat,
                height: 24,
                width: 24,
                color: context.colors.iconBrand,
                avoideResponsive: true,
              ),
            ),
          ),
    ],
  );

  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: CustomInkWellContainer(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openDetails(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.surfacePrimary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.colors.borderDefault),
          boxShadow: [
            BoxShadow(
              color: context.colors.overlayHeaderShadow,
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            _buildServiceDetails(context),
            const SizedBox(height: 12),
            Divider(height: 1, color: context.colors.borderDefault),
            const SizedBox(height: 12),
            _buildProviderRow(context),
          ],
        ),
      ),
    ),
  );
}

/// Built-in English/Arabic for the bookings page redesign; a real server
/// translation wins (in Arabic only if it is really Arabic).
const Map<String, List<String>> _bkTexts = {
  'bkSubtitle': [
    'Track and manage your service bookings',
    'تابع حجوزات خدماتك وأدِرها',
  ],
  'bkGeneral': ['General Booking', 'الحجوزات العامة'],
  'bk_all': ['All', 'الكل'],
  'bk_upcoming': ['Upcoming', 'القادمة'],
  'bk_ongoing': ['Ongoing', 'الجارية'],
  'bk_completed': ['Completed', 'المكتملة'],
  'bk_cancelled': ['Cancelled', 'الملغاة'],
};

String bkText(final BuildContext context, final String key) {
  final bool isArabic = Directionality.of(context).name == 'rtl';
  final String text = key.translate(context: context);
  if (text.isNotEmpty &&
      text != key &&
      (!isArabic || RegExp('[\u0600-\u06FF]').hasMatch(text))) {
    return text;
  }
  final List<String>? pair = _bkTexts[key];
  return pair == null ? key : pair[isArabic ? 1 : 0];
}
