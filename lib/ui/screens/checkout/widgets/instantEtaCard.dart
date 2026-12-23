import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Result of `get_instant_eta` for the checkout's provider and address.
class InstantEtaResult {
  const InstantEtaResult({
    required this.available,
    this.etaMin,
    this.etaMax,
    this.atStore = false,
    this.slotDate,
    this.slotTime,
    this.message,
  });

  final bool available;
  final int? etaMin;
  final int? etaMax;
  final bool atStore;
  final String? slotDate;
  final String? slotTime;
  final String? message;
}

class InstantEtaRepository {
  Future<InstantEtaResult> fetch({
    required final String providerId,
    required final bool atStore,
    final String? latitude,
    final String? longitude,
  }) async {
    final Map<String, dynamic> response = await ApiClient.post(
      url: ApiUrl.getInstantEta,
      parameter: {
        'partner_id': providerId,
        'at_store': atStore ? '1' : '0',
        if (!atStore && latitude != null) 'latitude': latitude,
        if (!atStore && longitude != null) 'longitude': longitude,
      },
      useAuthToken: true,
    );
    final data = response['data'];
    if (response['error'] == true ||
        data is! Map ||
        data['instant_available'] != true) {
      return InstantEtaResult(
        available: false,
        message: response['message']?.toString(),
      );
    }
    return InstantEtaResult(
      available: true,
      etaMin: int.tryParse(data['eta_min']?.toString() ?? ''),
      etaMax: int.tryParse(data['eta_max']?.toString() ?? ''),
      atStore: data['mode']?.toString() == 'at_store',
      slotDate: data['slot_date']?.toString(),
      slotTime: data['slot_time']?.toString(),
    );
  }
}

/// ⚡ Instant option of the Date & Time step, with the switch to a scheduled time.
class InstantEtaCard extends StatelessWidget {
  const InstantEtaCard({
    required this.isLoading,
    required this.result,
    required this.onChooseAnotherTime,
    super.key,
  });

  final bool isLoading;
  final InstantEtaResult? result;
  final VoidCallback onChooseAnotherTime;

  String _tr(
    final BuildContext context,
    final String key,
    final String fallback,
  ) {
    final String value = key.translate(context: context);
    return (value.isEmpty || value == key) ? fallback : value;
  }

  @override
  Widget build(final BuildContext context) {
    final InstantEtaResult? r = result;
    final bool available = r?.available ?? false;
    final String minLbl = _tr(context, 'minLbl', 'min');

    String title;
    String subtitle;
    if (isLoading || r == null) {
      title = _tr(
        context,
        'checkingInstantAvailability',
        'Checking who can come now...',
      );
      subtitle = '';
    } else if (available && r.etaMin != null && r.etaMax != null) {
      title = r.atStore
          ? '${_tr(context, 'readyIn', 'Ready in')} ${r.etaMin}–${r.etaMax} $minLbl'
          : '${_tr(context, 'estimatedArrivalIn', 'Estimated arrival in')} ${r.etaMin}–${r.etaMax} $minLbl';
      subtitle = _tr(
        context,
        'instantEtaDisclaimer',
        'Estimated time, confirmed once a technician is assigned.',
      );
    } else {
      title = _tr(
        context,
        'instantNotAvailableTitle',
        'This provider cannot come right now',
      );
      subtitle = _tr(
        context,
        'instantNotAvailableSubtitle',
        'Choose a date and time instead.',
      );
    }

    return CustomContainer(
      padding: const EdgeInsets.all(12),
      color: context.colors.surfacePrimary,
      borderRadius: 12,
      border: Border.all(
        color: available
            ? context.colors.borderBrand
            : context.colors.borderDefault,
        width: available ? 1.5 : 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomContainer(
                padding: const EdgeInsets.all(8),
                color: context.colors.backgroundBrandSubtle,
                borderRadius: 12,
                child: Icon(
                  Icons.bolt_rounded,
                  size: 18,
                  color: context.colors.iconBrand,
                ),
              ),
              const CustomSizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      _tr(context, 'instantBookingLbl', 'Instant booking'),
                      fontSize: 12,
                      color: context.colors.textSecondary,
                    ),
                    const CustomSizedBox(height: 2),
                    CustomText(
                      title,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: context.colors.textPrimary,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const CustomSizedBox(height: 2),
                      CustomText(
                        subtitle,
                        fontSize: 12,
                        color: context.colors.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (available)
                Icon(
                  Icons.check_circle,
                  size: 22,
                  color: context.colors.iconBrand,
                ),
            ],
          ),
          const CustomSizedBox(height: 10),
          Divider(height: 1, color: context.colors.borderDefault),
          CustomInkWellContainer(
            onTap: onChooseAnotherTime,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: context.colors.iconBrand,
                  ),
                  const CustomSizedBox(width: 8),
                  Expanded(
                    child: CustomText(
                      _tr(
                        context,
                        'chooseAnotherDateTime',
                        'Choose another date & time',
                      ),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.colors.textBrand,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
