import 'package:e_demand/ui/screens/quickService/quickServiceWidgets.dart';
import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/widgets/bookingAddressText.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingDetailSection.dart';
import 'package:flutter/material.dart';

class BookingDetailSummaryCard extends StatelessWidget {
  const BookingDetailSummaryCard({
    super.key,
    required this.bookingDetails,
    this.isOTPSystemEnabled = false,
    this.serviceName,
    this.serviceCategory,
    this.servicePrice,
  });

  final BookingDetailModel bookingDetails;
  final bool isOTPSystemEnabled;
  final String? serviceName;
  final String? serviceCategory;
  final String? servicePrice;

  bool get _hasServiceDetails => (serviceName ?? '').isNotEmpty;

  bool get _isAtStore => bookingDetails.bookingType == 'at_store';

  bool get _shouldShowOTP =>
      isOTPSystemEnabled &&
      (bookingDetails.otp ?? '').isNotEmpty &&
      bookingDetails.status != 'cancelled' &&
      bookingDetails.status != 'completed';

  MultipleDaysBookingRange? get _multipleDaysBooking =>
      bookingDetails.multipleDaysBooking;

  bool get _isCancelled => bookingDetails.status == 'cancelled';

  bool get _isPaymentFailedCancellation {
    final String status = (bookingDetails.paymentStatus ?? '').toLowerCase();
    return status == 'failed' || status == '2';
  }

  bool get _hasCancelReason =>
      (bookingDetails.cancellation?.cancelReason ?? '').isNotEmpty;

  bool get _showCancellationInfo =>
      _isCancelled && (_isPaymentFailedCancellation || _hasCancelReason);

  // multi-day booking times arrive as "HH:mm:ssZ"; localeFormatTime()
  // expects a plain "HH:mm" string.
  String _hhmmOf(final String? time) =>
      (time ?? '').length >= 5 ? time!.substring(0, 5) : (time ?? '');

  void _openMap(final BuildContext context) {
    if (!_isAtStore) return;
    UiUtils.openMap(
      context,
      latitude: bookingDetails.provider?.latitude,
      longitude: bookingDetails.provider?.longitude,
    );
  }

  Widget _buildDateTimeCell(
    final BuildContext context, {
    required final String icon,
    required final String label,
    required final String value,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CustomSvgPicture(
        svgImage: icon,
        height: 22,
        width: 22,
        color: context.colors.iconBrand,
        avoideResponsive: true,
      ),
      const CustomSizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              label,
              fontSize: 12,
              color: context.colors.textSecondary,
            ),
            const CustomSizedBox(height: 2),
            CustomText(
              value,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              maxLines: 2,
              color: context.colors.textPrimary,
            ),
          ],
        ),
      ),
    ],
  );

  String _dateText(final BuildContext context) => _multipleDaysBooking == null
      ? (bookingDetails.date ?? '').formatDate()
      : '${(_multipleDaysBooking!.startDate ?? '').formatDate()} ${'to'.translate(context: context)} ${(_multipleDaysBooking!.endDate ?? '').formatDate()}';

  String _timeText(final BuildContext context) => _multipleDaysBooking == null
      ? (bookingDetails.startTime ?? '').localeFormatTime()
      : '${_hhmmOf(_multipleDaysBooking!.startTime).localeFormatTime()} ${'to'.translate(context: context)} ${_hhmmOf(_multipleDaysBooking!.endTime).localeFormatTime()}';

  Widget _divider(final BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: CustomContainer(height: 1, color: context.colors.borderDefault),
  );

  @override
  Widget build(final BuildContext context) => BdCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomInkWellContainer(
          showRippleEffect: false,
          onTap: () => _openMap(context),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomSvgPicture(
                svgImage: AppAssets.mapPinArea,
                height: 24,
                width: 24,
                color: context.colors.iconBrand,
                avoideResponsive: true,
              ),
              const CustomSizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomText(
                      bdText(context, 'bdServiceLocation'),
                      fontSize: 12,
                      color: context.colors.textSecondary,
                    ),
                    const CustomSizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        CustomContainer(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          color: context.colors.backgroundBrandSubtle,
                          borderRadius: 8,
                          child: CustomText(
                            bdText(
                              context,
                              _isAtStore ? 'bdAtStore' : 'bdAtDoorstep',
                            ),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textBrand,
                          ),
                        ),
                        if (bookingDetails.quickService != null)
                          const QsTag(),
                      ],
                    ),
                    const CustomSizedBox(height: 6),
                    BookingAddressText(
                      bookingDetails.address ?? '',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: context.colors.textPrimary,
                    ),
                  ],
                ),
              ),
              if (_isAtStore) ...[
                const CustomSizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 26,
                  color: context.colors.iconBrand,
                ),
              ],
            ],
          ),
        ),
        _divider(context),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildDateTimeCell(
                context,
                icon: AppAssets.calendar,
                label: bdText(context, 'bdDate'),
                value: _dateText(context),
              ),
            ),
            Container(
              width: 1,
              height: 40,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: context.colors.borderDefault,
            ),
            Expanded(
              child: _buildDateTimeCell(
                context,
                icon: AppAssets.clock,
                label: bdText(context, 'bdTime'),
                value: _timeText(context),
              ),
            ),
          ],
        ),
        if (_hasServiceDetails) ...[
          _divider(context),
          CustomText(
            serviceName!,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: context.colors.textPrimary,
          ),
          if (bookingDetails.quickService != null) ...[
            const CustomSizedBox(height: 4),
            QsBookingLine(info: bookingDetails.quickService!),
          ],
          if ((serviceCategory ?? '').isNotEmpty) ...[
            const CustomSizedBox(height: 4),
            CustomText(
              serviceCategory!,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: context.colors.textBrand,
            ),
          ],
          const CustomSizedBox(height: 8),
          CustomText(
            (servicePrice ?? '0').priceFormat(
              context,
              currencySymbol: bookingDetails.currencySymbol,
              decimalPlaces: bookingDetails.currencyDecimalPlaces,
            ),
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: context.colors.textBrand,
          ),
        ],
        if (_shouldShowOTP) ...[
          _divider(context),
          CustomContainer(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: context.colors.backgroundBrandSubtle,
            borderRadius: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                CustomText(
                  'otp'.translate(context: context),
                  fontSize: 12,
                  color: context.colors.textPrimary,
                ),
                CustomText(
                  bookingDetails.otp ?? '',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: context.colors.textBrand,
                ),
              ],
            ),
          ),
        ],
        if (_showCancellationInfo) ...[
          _divider(context),
          _buildCancellationInfoBox(context),
        ],
      ],
    ),
  );

  Widget _buildCancellationInfoBox(final BuildContext context) {
    if (_isPaymentFailedCancellation) {
      return CustomContainer(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        color: context.colors.backgroundErrorSubtle,
        borderRadius: 8,
        child: CustomText(
          'bookingCancelledPaymentFailed'.translate(context: context),
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: context.colors.textError,
        ),
      );
    }
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      color: context.colors.backgroundErrorSubtle,
      borderRadius: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomText(
            'cancellationReason'.translate(context: context),
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: context.colors.textSecondary,
          ),
          const CustomSizedBox(height: 4),
          CustomText(
            bookingDetails.cancellation?.cancelReason ?? '',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: context.colors.textPrimary,
          ),
        ],
      ),
    );
  }
}
