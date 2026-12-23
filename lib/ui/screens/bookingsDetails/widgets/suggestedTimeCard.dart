import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// "The provider suggested another time": shows the new date/time with
/// Accept (booking confirmed at that time) and Decline (booking cancelled).
class SuggestedTimeCard extends StatefulWidget {
  const SuggestedTimeCard({
    required this.booking,
    required this.onAnswered,
    super.key,
  });

  final BookingDetailModel booking;

  /// Called with the fresh booking after the customer answered.
  final ValueChanged<BookingDetailModel> onAnswered;

  @override
  State<SuggestedTimeCard> createState() => _SuggestedTimeCardState();
}

class _SuggestedTimeCardState extends State<SuggestedTimeCard> {
  bool? _busyAccept; // true = accepting, false = declining, null = idle

  String _tr(final String key, final String fallback) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  String get _whenLabel {
    final String date = widget.booking.suggestedDate ?? '';
    final String time = widget.booking.suggestedTime ?? '';
    String day = date;
    String clock = time;
    try {
      day = date.formatDate();
    } catch (_) {}
    try {
      clock = time.formatTime();
    } catch (_) {}
    return '$day, $clock';
  }

  Future<void> _answer(final bool accept) async {
    if (_busyAccept != null) return;
    if (!accept) {
      final bool? sure = await showDialog<bool>(
        context: context,
        builder: (final ctx) => AlertDialog(
          title: Text(
            _tr('declineSuggestedTimeTitle', 'Decline the new time?'),
          ),
          content: Text(
            _tr('declineSuggestedTimeBody', 'Your booking will be cancelled.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.translate(context: context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_tr('declineLbl', 'Decline')),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
    }
    setState(() => _busyAccept = accept);
    try {
      final Map<String, dynamic> response = await ApiClient.post(
        url: ApiUrl.respondSuggestedTime,
        parameter: {
          ApiParam.orderId: widget.booking.id ?? '',
          'accept': accept ? '1' : '0',
        },
        useAuthToken: true,
      );
      if (response['error'] == true) {
        throw ApiException(response['message']?.toString() ?? '');
      }
      final BookingDetailModel fresh = await BookingRepository()
          .fetchBookingDetails(id: widget.booking.id ?? '');
      if (!mounted) return;
      UiUtils.showMessage(
        context,
        response['message']?.toString() ?? '',
        ToastificationType.success,
      );
      widget.onAnswered(fresh);
    } catch (e) {
      if (!mounted) return;
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    } finally {
      if (mounted) setState(() => _busyAccept = null);
    }
  }

  @override
  Widget build(final BuildContext context) {
    return CustomContainer(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      color: context.colors.backgroundPrimary,
      borderRadius: 12,
      border: Border.all(
        color: context.colors.iconBrand.withValues(alpha: 0.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, color: context.colors.iconBrand),
              const CustomSizedBox(width: 8),
              Expanded(
                child: CustomText(
                  _tr(
                    'newTimeSuggestedTitle',
                    'The provider suggested a new time',
                  ),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: context.colors.textPrimary,
                ),
              ),
            ],
          ),
          const CustomSizedBox(height: 8),
          CustomText(
            _whenLabel,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.colors.textPrimary,
          ),
          const CustomSizedBox(height: 4),
          CustomText(
            _tr(
              'newTimeSuggestedBody',
              'Accept to confirm your booking at this time, or decline to cancel it.',
            ),
            fontSize: 12,
            color: context.colors.textSecondary,
          ),
          const CustomSizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CustomRoundedButton(
                  widthPercentage: 1,
                  height: 44,
                  showBorder: true,
                  borderColor: context.colors.borderDefault,
                  backgroundColor: context.colors.backgroundPrimary,
                  titleColor: context.colors.textPrimary,
                  buttonTitle: _tr('declineLbl', 'Decline'),
                  onTap: () => _answer(false),
                  child: _busyAccept == false
                      ? CustomCircularProgressIndicator(
                          color: context.colors.iconBrand,
                        )
                      : null,
                ),
              ),
              const CustomSizedBox(width: 10),
              Expanded(
                child: CustomRoundedButton(
                  widthPercentage: 1,
                  height: 44,
                  showBorder: false,
                  backgroundColor: context.colors.backgroundBrand,
                  buttonTitle: _tr('acceptLbl', 'Accept'),
                  onTap: () => _answer(true),
                  child: _busyAccept == true
                      ? const CustomCircularProgressIndicator(
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
