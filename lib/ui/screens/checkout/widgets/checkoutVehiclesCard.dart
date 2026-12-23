import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Cars of the checkout: the plate field of each one with its add-ons right
/// below. Units of other services are listed only when they offer add-ons.
class CheckoutVehiclesCard extends StatefulWidget {
  const CheckoutVehiclesCard({
    required this.cart,
    required this.editable,
    required this.plateBuilder,
    super.key,
  });

  final Cart cart;

  /// Add-ons of a reordered booking are shown but cannot be changed.
  final bool editable;

  /// Plate field of the car with this [plateKey].
  final Widget Function(String key) plateBuilder;

  /// Identifies the plate of one car, so it keeps its text when other cars are
  /// added or removed.
  static String plateKey(final CartDetails item, final CartUnit unit) =>
      '${item.serviceId}-${unit.unitNo}';

  /// Plate keys in the order the server expects the plates.
  static List<String> plateKeys(final Cart cart) => [
    for (final CartDetails item in cart.cartDetails ?? const <CartDetails>[])
      if (item.requiresCarPlate)
        for (final CartUnit unit in item.units) plateKey(item, unit),
  ];

  static List<ServiceAddon> _addonsFor(
    final CartDetails item,
    final CartUnit unit, {
    required final bool editable,
  }) => editable ? item.availableAddons : item.addonsOf(unit);

  /// Whether the server sent the cart split per car.
  static bool hasContent(final Cart cart) =>
      (cart.cartDetails ?? const <CartDetails>[]).any(
        (final CartDetails item) =>
            item.units.isNotEmpty &&
            (item.requiresCarPlate || item.availableAddons.isNotEmpty),
      );

  @override
  State<CheckoutVehiclesCard> createState() => _CheckoutVehiclesCardState();
}

class _CheckoutVehiclesCardState extends State<CheckoutVehiclesCard> {
  /// Unit whose add-ons are open, only one at a time: null = the first one
  /// (the default), empty = none.
  String? _open;

  void _toggleOpen(
    final BuildContext header,
    final String key, {
    required final bool open,
  }) {
    setState(() => _open = open ? '' : key);
    if (open) return;
    // The list closed above may have moved this header off the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!header.mounted) return;
      Scrollable.ensureVisible(
        header,
        duration: const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _toggle(
    final CartDetails item,
    final CartUnit unit,
    final ServiceAddon addon,
  ) {
    final Set<int> ids = {...unit.addonIds};
    if (!ids.remove(addon.id)) ids.add(addon.id);
    context.read<CartCubit>().setUnitAddons(
      item,
      unit,
      ids,
      onError: (final Object e) {
        if (!mounted) return;
        final String reason = e is ApiException ? e.errorMessage : '';
        UiUtils.showMessage(
          context,
          reason.isEmpty ? addonText(context, 'addonNotSaved') : reason,
          ToastificationType.error,
        );
      },
    );
  }

  @override
  Widget build(final BuildContext context) {
    final List<(CartDetails, CartUnit)> units = [
      for (final CartDetails item
          in widget.cart.cartDetails ?? const <CartDetails>[])
        for (final CartUnit unit in item.units) (item, unit),
    ];
    final List<String> withAddons = [
      for (final (item, unit) in units)
        if (CheckoutVehiclesCard._addonsFor(
          item,
          unit,
          editable: widget.editable,
        ).isNotEmpty)
          CheckoutVehiclesCard.plateKey(item, unit),
    ];
    // Also back to the first one when the open car left the cart.
    final String? open = _open == '' || withAddons.contains(_open)
        ? _open
        : withAddons.firstOrNull;
    // The plate does not tell which service a car is for; only say it when
    // there is more than one.
    final bool severalServices =
        units.map((final u) => u.$1.serviceId).toSet().length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (item, unit) in units)
          Column(
            key: ValueKey(
              'vehicle-${CheckoutVehiclesCard.plateKey(item, unit)}',
            ),
            children: [
              if (item.requiresCarPlate)
                widget.plateBuilder(CheckoutVehiclesCard.plateKey(item, unit)),
              if (withAddons.contains(
                CheckoutVehiclesCard.plateKey(item, unit),
              ))
                _buildAddons(
                  item,
                  unit,
                  open: open == CheckoutVehiclesCard.plateKey(item, unit),
                  showService: severalServices || !item.requiresCarPlate,
                ),
            ],
          ),
      ],
    );
  }

  /// Add-ons of one car, or of one unit of a service without a car.
  Widget _buildAddons(
    final CartDetails item,
    final CartUnit unit, {
    required final bool open,
    required final bool showService,
  }) {
    final List<ServiceAddon> addons = CheckoutVehiclesCard._addonsFor(
      item,
      unit,
      editable: widget.editable,
    );
    final List<ServiceAddon> picked = item.addonsOf(unit);
    final double total = picked.fold(
      0,
      (final double sum, final ServiceAddon a) => sum + a.price,
    );
    final String service = [
      item.serviceDetails?.translatedTitle ?? '',
      if (!item.requiresCarPlate && item.units.length > 1) '${unit.unitNo}',
    ].where((final s) => s.isNotEmpty).join(' · ');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.colors.backgroundBrandSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.borderBrand.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(
            builder: (final BuildContext header) => Semantics(
              button: true,
              expanded: open,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _toggleOpen(
                  header,
                  CheckoutVehiclesCard.plateKey(item, unit),
                  open: open,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CustomText(
                            picked.isEmpty
                                ? '+ ${addonText(context, 'addons')}'
                                : addonText(context, 'addons'),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textBrand,
                          ),
                          if (showService && service.isNotEmpty)
                            CustomText(
                              service,
                              fontSize: 12,
                              maxLines: 2,
                              color: context.colors.textSecondary,
                            ),
                        ],
                      ),
                    ),
                    if (picked.isNotEmpty) ...[
                      const CustomSizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          CustomText(
                            '${picked.length} ${addonText(context, 'addonsSelected')}',
                            fontSize: 12,
                            color: context.colors.textSecondary,
                          ),
                          CustomText(
                            '+ ${total.toStringAsFixed(2).countryPriceFormat(context)}',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ],
                      ),
                    ],
                    const CustomSizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: context.colors.borderBrand.withAlpha(45),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        open
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 24,
                        color: context.colors.textBrand,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            for (final ServiceAddon addon in addons)
              _buildAddon(
                addon,
                ticked: unit.addonIds.contains(addon.id),
                onTap: widget.editable
                    ? () => _toggle(item, unit, addon)
                    : null,
              ),
        ],
      ),
    );
  }

  /// Card of one add-on; a ticked one stands out with a brand border.
  Widget _buildAddon(
    final ServiceAddon addon, {
    required final bool ticked,
    required final VoidCallback? onTap,
  }) => Semantics(
    checked: ticked,
    button: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: ticked
            ? Color.alphaBlend(
                context.colors.borderBrand.withAlpha(20),
                context.colors.surfacePrimary,
              )
            : context.colors.surfacePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: context.colors.borderBrand.withAlpha(ticked ? 255 : 60),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // "Next" on the keyboard goes from plate to plate.
          canRequestFocus: false,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  ticked ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 22,
                  color: ticked
                      ? context.colors.textBrand
                      : context.colors.iconSecondary,
                ),
                const CustomSizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(
                        addon.name,
                        fontSize: 13,
                        maxLines: 2,
                        color: context.colors.textPrimary,
                      ),
                      if (addon.extraMinutes > 0)
                        CustomText(
                          '+${addon.extraMinutes} ${addonText(context, 'addonExtraMinutes')}',
                          fontSize: 11,
                          color: context.colors.textSecondary,
                        ),
                    ],
                  ),
                ),
                const CustomSizedBox(width: 8),
                CustomText(
                  '+ ${addon.price.toStringAsFixed(2).countryPriceFormat(context)}',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.colors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
