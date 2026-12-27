import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';

import 'quickServiceTexts.dart';

/// The pink of the Quick Service tag and accents (mockup).
const Color qsPink = Color(0xFFE64980);

/// White card with the soft border used on every Quick Service screen.
class QsCard extends StatelessWidget {
  const QsCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(final BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? context.colors.surfacePrimary,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor ?? context.colors.borderMuted),
    ),
    child: child,
  );
}

class QsSectionTitle extends StatelessWidget {
  const QsSectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: CustomText(
            text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.colors.textPrimary,
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// Rounded square with the section's icon.
class QsIconTile extends StatelessWidget {
  const QsIconTile(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(final BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: context.colors.backgroundBrand.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: 21, color: context.colors.backgroundBrand),
  );
}

/// Pill that can be selected (hours, days, times).
class QsChip extends StatelessWidget {
  const QsChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subLabel,
    this.icon,
    this.enabled = true,
    this.compact = false,
    super.key,
  });

  final String label;
  final String? subLabel;
  final IconData? icon;
  final bool selected;
  final bool enabled;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(final BuildContext context) {
    final Color brand = context.colors.backgroundBrand;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 2 : 14,
            vertical: icon != null
                ? 4
                : compact
                ? 7
                : 10,
          ),
          decoration: BoxDecoration(
            color: selected ? brand : context.colors.surfacePrimary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? brand : context.colors.borderDefault,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : context.colors.textSecondary,
                ),
              ],
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CustomText(
                  label,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : context.colors.textPrimary,
                ),
              ),
              if (subLabel != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CustomText(
                    subLabel!,
                    fontSize: 11,
                    color: selected
                        ? Colors.white.withValues(alpha: 0.85)
                        : context.colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A choice card with a radio mark (materials, now / schedule). Every text
/// stays on one line, so two cards side by side always have the same height.
class QsOptionCard extends StatelessWidget {
  const QsOptionCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    required this.icon,
    this.iconBeside = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Icon next to the texts instead of above them.
  final bool iconBeside;

  /// One line of fixed height; a text too long for it gets a little smaller.
  Widget _line(final double height, final Widget text) => SizedBox(
    height: height,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: text,
    ),
  );

  @override
  Widget build(final BuildContext context) {
    final Color brand = context.colors.backgroundBrand;
    final Widget iconView = Icon(
      icon,
      size: 22,
      color: selected ? brand : context.colors.textSecondary,
    );
    final Widget radio = Icon(
      selected ? Icons.radio_button_checked : Icons.radio_button_off,
      size: 18,
      color: selected ? brand : context.colors.borderStrong,
    );
    final Widget titleView = _line(
      20.rf(context),
      CustomText(
        title,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: context.colors.textPrimary,
      ),
    );
    final Widget subtitleView = _line(
      17.rf(context),
      CustomText(subtitle, fontSize: 11.5, color: context.colors.textSecondary),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? context.colors.backgroundBrandSubtle
              : context.colors.surfacePrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? brand : context.colors.borderDefault,
            width: 1.4,
          ),
        ),
        child: iconBeside
            ? Row(
                children: [
                  iconView,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: titleView),
                            const SizedBox(width: 4),
                            radio,
                          ],
                        ),
                        subtitleView,
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [iconView, const Spacer(), radio]),
                  const SizedBox(height: 4),
                  titleView,
                  subtitleView,
                ],
              ),
      ),
    );
  }
}

class QsPrimaryButton extends StatelessWidget {
  const QsPrimaryButton({
    required this.label,
    required this.onTap,
    this.loading = false,
    this.color,
    this.outlined = false,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final Color? color;
  final bool outlined;

  @override
  Widget build(final BuildContext context) {
    final Color c = color ?? context.colors.backgroundBrand;
    final Widget child = loading
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Colors.white,
            ),
          )
        : Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: outlined ? c : Colors.white,
            ),
          );
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: outlined
          ? OutlinedButton(
              onPressed: loading ? null : onTap,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: c, width: 1.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: child,
            )
          : ElevatedButton(
              onPressed: loading ? null : onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: c,
                disabledBackgroundColor: c.withValues(alpha: 0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: child,
            ),
    );
  }
}

/// The small pink "QUICK SERVICE" label of bookings.
class QsTag extends StatelessWidget {
  const QsTag({super.key});

  @override
  Widget build(final BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: qsPink.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.bolt_rounded, size: 13, color: qsPink),
        const SizedBox(width: 2),
        Text(
          qsText(context, 'qsTag'),
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: qsPink,
            letterSpacing: 0.4,
          ),
        ),
      ],
    ),
  );
}

class QsPriceRow extends StatelessWidget {
  const QsPriceRow(this.label, this.value, {this.bold = false, super.key});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(final BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: CustomText(
            label,
            fontSize: bold ? 15 : 13.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: bold
                ? context.colors.textPrimary
                : context.colors.textSecondary,
          ),
        ),
        CustomText(
          value,
          fontSize: bold ? 16 : 13.5,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          color: context.colors.textPrimary,
        ),
      ],
    ),
  );
}

/// "2 cleaners · 3 hrs · with materials" of a Quick Service booking.
class QsBookingLine extends StatelessWidget {
  const QsBookingLine({required this.info, super.key});

  final QuickServiceBookingInfo info;

  @override
  Widget build(final BuildContext context) => CustomText(
    qsFormat(context, 'qsSummaryLine', {
      'c': info.cleaners,
      'cleaners': qsText(
        context,
        info.cleaners == 1 ? 'qsCleaner' : 'qsCleaners',
      ),
      'h': info.hours,
      'm': qsText(
        context,
        info.withMaterials ? 'qsWithMaterialsShort' : 'qsWithoutMaterialsShort',
      ),
    }),
    fontSize: 12,
    color: qsPink,
    fontWeight: FontWeight.w600,
  );
}

/// "Which materials will Khidma Plus bring?" sheet, opened from the info icon
/// next to Cleaning materials. Every text is a language key (English + Arabic),
/// so the admin can change it in the app language files.
Future<void> showQsMaterialsSheet(final BuildContext context) {
  const List<String> products = [
    'qsKitFloor',
    'qsKitMultipurpose',
    'qsKitKitchen',
    'qsKitBathroom',
    'qsKitToilet',
    'qsKitGlass',
  ];
  const List<String> equipment = [
    'qsKitVacuum',
    'qsKitMop',
    'qsKitBucket',
    'qsKitMicrofiber',
    'qsKitSponge',
    'qsKitScouring',
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (final sheetContext) {
      final Color brand = sheetContext.colors.backgroundBrand;
      Widget chips(final List<String> keys) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final k in keys)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
              ),
              child: Text(
                qsText(sheetContext, k),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      );
      Widget heading(final String key) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 7),
        child: Text(
          qsText(sheetContext, key),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      return DecoratedBox(
        // The whole sheet is brand blue.
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [brand, Color.lerp(brand, Colors.black, 0.25)!],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: CustomText(
                          qsText(sheetContext, 'qsKitTitle'),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                  child: Column(
                    children: [
                      // Your own product photo (transparent PNG) goes in
                      // assets/images/qs_cleaning_kit.png; until it exists
                      // the cleaning icon is shown instead.
                      Image.asset(
                        'assets/images/qs_cleaning_kit.png',
                        height: 140,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.cleaning_services_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                      heading('qsKitProducts'),
                      chips(products),
                      heading('qsKitEquipment'),
                      chips(equipment),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
