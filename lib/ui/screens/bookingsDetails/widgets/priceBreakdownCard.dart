import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingDetailSection.dart';
import 'package:flutter/material.dart';

class PriceBreakdownCard extends StatefulWidget {
  const PriceBreakdownCard({super.key, required this.bookingDetails});

  final BookingDetailModel bookingDetails;

  @override
  State<PriceBreakdownCard> createState() => _PriceBreakdownCardState();
}

class _PriceBreakdownCardState extends State<PriceBreakdownCard> {
  bool _expanded = true;

  bool _isPositive(final String? value) {
    if (value == null || value.isEmpty) return false;
    return (double.tryParse(value.replaceAll(',', '')) ?? 0) > 0;
  }

  // Card gateways show as a generic "Online" label instead of the provider name.
  String _paymentMethodLabel(BuildContext context, String? method) {
    final m = (method ?? '').trim().toLowerCase();
    if (m.isEmpty) return '';
    final String? fixed = paymentMethodLabel(context, m);
    if (fixed != null) return fixed;
    return m.translate(context: context);
  }

  ({Color background, Color text}) _statusColors(
    final BuildContext context,
    final String status,
  ) {
    switch (status.toLowerCase()) {
      case 'success':
      case 'completed':
      case '1':
        return (
          background: context.colors.backgroundSuccessSubtle,
          text: context.colors.textSuccess,
        );
      case 'failed':
      case '2':
        return (
          background: context.colors.backgroundErrorSubtle,
          text: context.colors.textError,
        );
      default:
        return (
          background: context.colors.backgroundWarningSubtle,
          text: context.colors.textWarning,
        );
    }
  }

  double _sumAmounts(final Iterable<String?> values) => values.fold(
    0.0,
    (final total, final value) =>
        total + (double.tryParse((value ?? '0').replaceAll(',', '')) ?? 0.0),
  );

  Widget _buildLineItem(
    final BuildContext context, {
    required final String label,
    required final String amount,
    final bool emphasize = false,
    final Color? labelColor,
    final Color? amountColor,
    final FontWeight? amountFontWeight,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: CustomText(
            label,
            fontSize: emphasize ? 14 : 13,
            fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
            color:
                labelColor ??
                (emphasize
                    ? context.colors.textPrimary
                    : context.colors.textSecondary),
          ),
        ),
        CustomText(
          amount,
          fontSize: emphasize ? 14 : 13,
          fontWeight:
              amountFontWeight ??
              (emphasize ? FontWeight.w500 : FontWeight.w400),
          color: amountColor ?? context.colors.textPrimary,
        ),
      ],
    ),
  );

  String _money(final double amount) => amount.toString().priceFormat(
    context,
    currencySymbol: widget.bookingDetails.currencySymbol,
    decimalPlaces: widget.bookingDetails.currencyDecimalPlaces,
  );

  // A charge row; when it carries tax its arrow opens base price + each tax.
  Widget _buildTaxGroupRow(
    final BuildContext context, {
    required final String key,
    required final String title,
    required final TaxGroup group,
    required final String prefix,
  }) {
    final taxes = group.components.where((final c) => c.amount > 0).toList();
    final amount = '$prefix${_money(group.totalWithTax)}';
    if (taxes.isEmpty) {
      return _buildLineItem(
        context,
        label: title,
        amount: amount,
        labelColor: context.colors.textPrimary,
      );
    }

    String percent(final double p) =>
        p == p.roundToDouble() ? p.toInt().toString() : p.toString();

    return ExpandableChargeRow(
      key: ValueKey(key),
      title: title,
      amount: amount,
      fontSize: 12,
      padding: const EdgeInsets.symmetric(vertical: 4),
      detailsGap: 4,
      details: [
        _buildLineItem(
          context,
          label: 'basePrice'.translate(context: context),
          amount: _money(group.baseAmount),
          labelColor: context.colors.textTertiary,
          amountColor: context.colors.textSecondary,
        ),
        for (final c in taxes)
          _buildLineItem(
            context,
            label:
                '${c.name.isEmpty ? 'tax'.translate(context: context) : c.name}'
                '${c.percentage > 0 ? ' (${percent(c.percentage)}%)' : ''}',
            amount: '+ ${_money(c.amount)}',
            labelColor: context.colors.textTertiary,
            amountColor: context.colors.textSecondary,
          ),
      ],
    );
  }

  // Services, visiting charge, fees (each with its own tax) and the promo, so
  // the visible rows add up to `final_total`.
  List<Widget> _buildTaxBreakdownRows(
    final BuildContext context,
    final BookingDetailModel booking,
  ) {
    final groups = booking.tax!.breakdown!.groups;
    final atStore = booking.bookingType == 'at_store';
    final rows = <Widget>[];
    final shown = <String>{};

    final double addonsTotal = (booking.services ?? const []).fold(
      0,
      (final double sum, final s) => sum + s.addonsTotal,
    );
    if (addonsTotal > 0 && groups['services'] != null) {
      rows.addAll([
        _buildLineItem(
          context,
          label: addonText(context, 'servicesTotal'),
          amount: _money(groups['services']!.totalWithTax - addonsTotal),
        ),
        _buildLineItem(
          context,
          label: addonText(context, 'addonsTotal'),
          amount: _money(addonsTotal),
        ),
      ]);
    }

    String titleOf(final String key, final TaxGroup group) {
      if (key == 'services' && addonsTotal > 0) {
        return 'subTotal'.translate(context: context);
      }
      if (group.title.isNotEmpty) return group.title;
      if (key == 'visiting_charges') {
        return 'visitingCharge'.translate(context: context);
      }
      if (key == 'services') return 'services'.translate(context: context);
      return booking.fees
              ?.where((final f) => 'fee_${f.id}' == key)
              .firstOrNull
              ?.title ??
          '';
    }

    void addGroup(final String key) {
      final group = groups[key];
      if (group == null || !shown.add(key)) return;
      rows.add(
        _buildTaxGroupRow(
          context,
          key: key,
          title: titleOf(key, group),
          group: group,
          prefix: key == 'services' ? '' : '+ ',
        ),
      );
    }

    addGroup('services');
    if (!atStore) {
      if (groups.containsKey('visiting_charges')) {
        addGroup('visiting_charges');
      } else if (_isPositive(booking.visitingCharges)) {
        rows.add(
          _buildLineItem(
            context,
            label: 'visitingCharge'.translate(context: context),
            amount:
                '+ ${(booking.visitingCharges ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
          ),
        );
      }
    }
    for (final fee in booking.fees ?? const <BookingFee>[]) {
      if (groups.containsKey('fee_${fee.id}')) {
        addGroup('fee_${fee.id}');
      } else {
        rows.add(
          _buildLineItem(
            context,
            label: fee.title ?? '',
            amount:
                '+ ${(fee.calculatedAmount ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
          ),
        );
      }
    }
    for (final key in groups.keys) {
      if (atStore && key == 'visiting_charges') continue;
      addGroup(key);
    }

    final promoDiscount = double.tryParse(booking.promoDiscount ?? '') ?? 0;
    if ((booking.promoCode ?? '').isNotEmpty && promoDiscount > 0) {
      final promoTax = double.tryParse(booking.promoTaxReduction ?? '') ?? 0;
      final promoLabel =
          '${'promoCode'.translate(context: context)} (${booking.promoCode})';
      // The discount comes off the price before tax, so the tax drops too: one
      // row for the total saving, its arrow explains the split.
      rows.add(
        promoTax > 0
            ? ExpandableChargeRow(
                key: const ValueKey('promo'),
                title: promoLabel,
                amount: '- ${_money(promoDiscount + promoTax)}',
                fontSize: 12,
                padding: const EdgeInsets.symmetric(vertical: 4),
                detailsGap: 4,
                details: [
                  _buildLineItem(
                    context,
                    label: 'discount'.translate(context: context),
                    amount: '- ${_money(promoDiscount)}',
                    labelColor: context.colors.textTertiary,
                    amountColor: context.colors.textSecondary,
                  ),
                  _buildLineItem(
                    context,
                    label: 'promoTaxReduction'.translate(context: context),
                    amount: '- ${_money(promoTax)}',
                    labelColor: context.colors.textTertiary,
                    amountColor: context.colors.textSecondary,
                  ),
                ],
              )
            : _buildLineItem(
                context,
                label: promoLabel,
                amount: '- ${_money(promoDiscount)}',
              ),
      );
    }
    return rows;
  }

  @override
  Widget build(final BuildContext context) {
    final booking = widget.bookingDetails;
    final paymentStatus = booking.paymentStatus ?? '';
    final statusColors = _statusColors(context, paymentStatus);

    return BdSection(
      icon: Icons.receipt_long_outlined,
      title: bdText(context, 'bdInvoiceDetails'),
      onHeaderTap: () => setState(() => _expanded = !_expanded),
      trailing: Icon(
        _expanded
            ? Icons.keyboard_arrow_up_rounded
            : Icons.keyboard_arrow_down_rounded,
        size: 26,
        color: context.colors.iconPrimary,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_expanded) ...[
            if ((booking.additionalCharges ?? []).isNotEmpty) ...[
              ...booking.additionalCharges!.map(
                (charge) => _buildLineItem(
                  context,
                  label: charge.name ?? '',
                  amount:
                      "+ ${(charge.charge ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}",
                ),
              ),
              // for (final charge in booking.additionalCharges ?? [])
              //   _buildLineItem(
              //     context,
              //     label: charge.name ?? '',
              //     amount: '+ ${(charge.charge ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
              //   ),
              _buildLineItem(
                context,
                label: 'totalAdditionalCharges'.translate(context: context),
                amount:
                    _sumAmounts(
                      booking.additionalCharges!.map((final c) => c.charge),
                    ).toString().priceFormat(
                      context,
                      currencySymbol: booking.currencySymbol,
                      decimalPlaces: booking.currencyDecimalPlaces,
                    ),
                emphasize: true,
              ),
              const CustomSizedBox(height: 8),
              CustomSizedBox(
                height: 1,
                width: double.infinity,
                child: DashedRect(
                  color: context.colors.borderDefault,
                  strokeWidth: 1,
                  gap: 4,
                ),
              ),
              const CustomSizedBox(height: 8),
            ],
            if (booking.tax?.breakdown?.groups.isNotEmpty ?? false)
              ..._buildTaxBreakdownRows(context, booking)
            else ...[
              _buildLineItem(
                context,
                label: bdText(context, 'bdServiceAmount'),
                amount: (booking.baseTotal ?? '0').priceFormat(
                  context,
                  currencySymbol: booking.currencySymbol,
                  decimalPlaces: booking.currencyDecimalPlaces,
                ),
              ),
              if (_isPositive(booking.tax?.taxAmount))
                _buildLineItem(
                  context,
                  label: 'tax'.translate(context: context),
                  // Tax already folded into base_total when included — showing
                  // it with a "+" would make the visible lines double-count it.
                  amount: booking.tax!.isIncluded
                      ? (booking.tax?.taxAmount ?? '0').priceFormat(
                          context,
                          currencySymbol: booking.currencySymbol,
                          decimalPlaces: booking.currencyDecimalPlaces,
                        )
                      : '+ ${(booking.tax?.taxAmount ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
                ),
              if (booking.bookingType != 'at_store' &&
                  _isPositive(booking.visitingCharges))
                _buildLineItem(
                  context,
                  label: 'visitingCharge'.translate(context: context),
                  amount:
                      '+ ${(booking.visitingCharges ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
                ),
              if ((booking.promoCode ?? '').isNotEmpty &&
                  _isPositive(booking.promoDiscount))
                _buildLineItem(
                  context,
                  label:
                      '${'promoCode'.translate(context: context)} (${booking.promoCode})',
                  amount:
                      '- ${(booking.promoDiscount ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}',
                ),
              if (booking.fees != null && booking.fees!.isNotEmpty)
                ...booking.fees!.map(
                  (fee) => _buildLineItem(
                    context,
                    label: fee.title ?? '',
                    amount:
                        "+ ${(fee.calculatedAmount ?? '0').priceFormat(context, currencySymbol: booking.currencySymbol, decimalPlaces: booking.currencyDecimalPlaces)}",
                  ),
                ),
            ],
            const CustomSizedBox(height: 8),
          ],
          CustomContainer(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: bdSoftBg(context),
            borderRadius: 10,
            child: Row(
              children: [
                Expanded(
                  child: CustomText(
                    bdText(context, 'bdTotalAmount'),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.colors.textPrimary,
                  ),
                ),
                CustomText(
                  (booking.finalTotal ?? '0').priceFormat(
                    context,
                    currencySymbol: booking.currencySymbol,
                    decimalPlaces: booking.currencyDecimalPlaces,
                  ),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.colors.textBrand,
                ),
              ],
            ),
          ),
          const CustomSizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.credit_card_outlined,
                size: 18,
                color: context.colors.iconSecondary,
              ),
              const CustomSizedBox(width: 8),
              Expanded(
                child: CustomText(
                  '${bdText(context, 'bdPaymentMode')}: ${_paymentMethodLabel(context, booking.paymentMethod)}',
                  fontSize: 13,
                  maxLines: 2,
                  color: context.colors.textPrimary,
                ),
              ),
              const CustomSizedBox(width: 8),
              CustomContainer(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                color: statusColors.background,
                borderRadius: 8,
                child: CustomText(
                  paymentStatus.isEmpty
                      ? 'pending'.translate(context: context)
                      : paymentStatus.translate(context: context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: statusColors.text,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
