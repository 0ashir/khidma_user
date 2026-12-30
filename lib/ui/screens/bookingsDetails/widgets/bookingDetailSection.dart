import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Built-in English/Arabic for the booking details redesign. A server
/// translation wins when it exists (in Arabic only if it is really Arabic).
const Map<String, List<String>> _bdTexts = {
  'bdBookingNo': ['Booking #{id}', 'حجز #{id}'],
  'bdServiceLocation': ['Service Location', 'موقع الخدمة'],
  'bdAtDoorstep': ['At Doorstep', 'عند الباب'],
  'bdAtStore': ['At Store', 'في المتجر'],
  'bdDate': ['Date', 'التاريخ'],
  'bdTime': ['Time', 'الوقت'],
  'bdServices': ['Services', 'الخدمات'],
  'bdServiceProvider': ['Service Provider', 'مقدم الخدمة'],
  'bdInvoiceDetails': ['Invoice Details', 'تفاصيل الفاتورة'],
  'bdServiceAmount': ['Service Amount', 'قيمة الخدمة'],
  'bdTotalAmount': ['Total Amount', 'المبلغ الإجمالي'],
  'bdPaymentMode': ['Payment Mode', 'طريقة الدفع'],
  'bdQty': ['{n} Qty', 'الكمية {n}'],
};

String bdText(
  final BuildContext context,
  final String key, [
  final Map<String, String> values = const {},
]) {
  final bool isArabic = Directionality.of(context).name == 'rtl';
  String text = key.translate(context: context);
  final bool serverOk =
      text.isNotEmpty &&
      text != key &&
      (!isArabic || RegExp('[\u0600-\u06FF]').hasMatch(text));
  if (!serverOk) {
    final List<String>? pair = _bdTexts[key];
    text = pair == null ? key : pair[isArabic ? 1 : 0];
  }
  values.forEach((final k, final v) => text = text.replaceAll('{$k}', v));
  return text;
}

/// Very light tint used behind section headers (same as the Services page
/// custom-request box and the provider page category bars).
Color bdSoftBg(final BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? context.colors.backgroundBrandSubtle
    : const Color(0xFFF7F6FB);

/// White rounded card with a soft border and shadow.
class BdCard extends StatelessWidget {
  const BdCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(final BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    clipBehavior: Clip.antiAlias,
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
    child: child,
  );
}

/// A section: light purple title bar (icon + bold title, optional trailing)
/// on top of a white card body.
class BdSection extends StatelessWidget {
  const BdSection({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
    this.onHeaderTap,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onHeaderTap;

  @override
  Widget build(final BuildContext context) => BdCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onHeaderTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            color: bdSoftBg(context),
            child: Row(
              children: [
                Icon(icon, size: 22, color: context.colors.iconBrand),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomText(
                    title,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.colors.textPrimary,
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(12), child: child),
      ],
    ),
  );
}
