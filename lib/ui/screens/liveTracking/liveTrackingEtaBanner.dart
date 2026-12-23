import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// "Arriving in ~8 min · 4.4 km" over the live map (and under the mini map),
/// with the switch that shares the customer's position with the technician.
class LiveTrackingEtaBanner extends StatelessWidget {
  const LiveTrackingEtaBanner({
    required this.data,
    this.compact = false,
    this.showShareSwitch = false,
    super.key,
  });

  final LiveTrackingDataModel data;
  final bool compact;
  final bool showShareSwitch;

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
    final bool arrived = data.orderStatus == 'arrived';
    String title;
    String? subtitle;
    if (arrived) {
      title = _tr(context, 'technicianArrived', 'Your technician has arrived');
    } else if (data.etaMinutes != null) {
      title =
          '${_tr(context, 'arrivingIn', 'Arriving in')} ~${data.etaMinutes} ${_tr(context, 'minLbl', 'min')}';
      if (data.distanceMeters != null) {
        final double km = data.distanceMeters! / 1000;
        subtitle =
            '${km.toStringAsFixed(km < 10 ? 1 : 0)} ${_tr(context, 'kmLbl', 'km')} ${_tr(context, 'awayLbl', 'away')}';
      }
    } else {
      title = _tr(
        context,
        'technicianOnTheWay',
        'Your technician is on the way',
      );
    }

    final Widget info = Row(
      children: [
        Icon(
          arrived ? Icons.place_rounded : Icons.directions_car_rounded,
          size: compact ? 18 : 22,
          color: context.colors.iconBrand,
        ),
        const CustomSizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomText(
                title,
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w600,
                color: context.colors.textPrimary,
              ),
              if (subtitle != null)
                CustomText(
                  subtitle,
                  fontSize: 12,
                  color: context.colors.textSecondary,
                ),
            ],
          ),
        ),
      ],
    );

    if (compact) return info;

    return CustomContainer(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      color: context.colors.surfacePrimary,
      borderRadius: 12,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.12),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          info,
          if (showShareSwitch) ...[
            const CustomSizedBox(height: 6),
            Divider(height: 1, color: context.colors.borderDefault),
            ValueListenableBuilder<bool>(
              valueListenable: GetLiveTrackingDataCubit.shareMyLocation,
              builder: (context, sharing, _) => Row(
                children: [
                  Expanded(
                    child: CustomText(
                      _tr(
                        context,
                        'shareMyLocationWithTechnician',
                        'Share my live location with the technician',
                      ),
                      fontSize: 12,
                      color: context.colors.textSecondary,
                    ),
                  ),
                  Switch.adaptive(
                    value: sharing,
                    onChanged: GetLiveTrackingDataCubit.setShareMyLocation,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
