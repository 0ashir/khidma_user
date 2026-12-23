import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

const Color _blue = Color(0xFF1438F5);
const Color _ink = Color(0xFF14213D);
const Color _line = Color(0xFFD5DEF5);

/// Also the background of the AFS card page (`--soft` in payment_page.php), so
/// the card fields look like part of this box.
const Color afsPanelColor = Color(0xFFF3F7FF);

/// The payment choices shown during checkout and later booking payments.
class PaymentMethodSelector extends StatelessWidget {
  const PaymentMethodSelector({
    required this.methods,
    required this.selectedMethod,
    required this.onSelected,
    this.title,
    this.cardForm,
    super.key,
  });

  final List<Map<String, dynamic>> methods;
  final String? selectedMethod;
  final ValueChanged<String> onSelected;
  final String? title;

  /// Shown under the AFS card choice while it is selected.
  final Widget? cardForm;

  String _paymentText(BuildContext context, String key, String fallback) {
    final translated = key.translate(context: context);
    return translated == key || translated.isEmpty ? fallback : translated;
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color line = dark ? context.colors.borderDefault : _line;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? context.colors.surfacePrimary : afsPanelColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.credit_card_outlined, color: _blue, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title ?? afsText(context, 'paymentMethodTitle'),
                  style: TextStyle(
                    color: dark ? context.colors.textPrimary : _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...methods.map((method) {
            final type = (method['paymentType'] ?? '').toString();
            final isSelected = selectedMethod == type;
            final isCash = type == 'cod';
            final isCard = const [
              'stripe',
              'razorpay',
              'cashfree',
              AfsMethod.card,
            ].contains(type);
            final methodTitle = (method['title'] ?? '').toString();
            // Extra charges are paid after the service already, so there the plain
            // "Cash Payment" wording stays.
            final bool atCheckout = title == null;
            final String name = isCash
                ? atCheckout
                      ? afsText(context, 'payAfterService')
                      : cashPaymentLabel(context)
                : type == AfsMethod.card
                ? afsText(context, 'bankCard')
                : type == AfsMethod.googlePay
                ? afsText(context, 'googlePay')
                : type == AfsMethod.applePay
                ? _paymentText(context, 'applePay', 'Apple Pay')
                : isCard
                ? _paymentText(
                    context,
                    'creditDebitCard',
                    'Credit / Debit Card',
                  )
                : methodTitle.trim().toLowerCase() == 'apple pay'
                ? _paymentText(context, 'applePay', 'Apple Pay')
                : methodTitle;
            final description = isCash && atCheckout
                ? afsText(context, 'cashUponCompletion')
                : isCash
                ? _paymentText(
                    context,
                    'payAtServiceDescription',
                    'Pay in cash upon service completion',
                  )
                : type == AfsMethod.card
                ? afsText(context, 'bankCardBrands')
                : AfsMethod.isAfs(type)
                ? afsText(context, 'fastSecurePayment')
                : isCard
                ? _paymentText(
                    context,
                    'acceptedCards',
                    'Visa, Mastercard, AMEX',
                  )
                : (method['description'] ?? '').toString().translate(
                    context: context,
                  );
            final Widget tile = Padding(
              padding: const EdgeInsets.only(top: 7),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelected(type),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? dark
                              ? _blue.withValues(alpha: 0.2)
                              : const Color(0xFFE6ECFF)
                        : dark
                        ? Colors.transparent
                        : const Color(0xFFFAFBFF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? _blue : line,
                      width: isSelected ? 1.4 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      _RadioMark(selected: isSelected),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: dark ? context.colors.textPrimary : _ink,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (description.isNotEmpty)
                              Text(
                                description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isCash)
                        const Icon(
                          Icons.payments_outlined,
                          color: Color(0xFF1E9E4A),
                          size: 28,
                        )
                      else if (isCard)
                        const _CardMarks()
                      else if (AfsMethod.isAfs(type))
                        _WalletMark(apple: type == AfsMethod.applePay)
                      else if ((method['image'] ?? '').toString().isNotEmpty)
                        CustomSvgPicture(
                          svgImage: method['image'].toString(),
                          height: 24,
                          width: 24,
                        ),
                    ],
                  ),
                ),
              ),
            );
            if (cardForm == null || !isSelected || type != AfsMethod.card) {
              return tile;
            }
            return Column(children: [tile, cardForm!]);
          }),
        ],
      ),
    );
  }
}

class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      border: Border.all(
        color: selected ? _blue : const Color(0xFF8A94AD),
        width: 1.6,
      ),
    ),
    child: selected
        ? Container(
            width: 11,
            height: 11,
            decoration: const BoxDecoration(
              color: _blue,
              shape: BoxShape.circle,
            ),
          )
        : null,
  );
}

/// The Visa and Mastercard marks. Always left to right, also in Arabic.
class _CardMarks extends StatelessWidget {
  const _CardMarks();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    textDirection: TextDirection.ltr,
    children: [
      const Text(
        'VISA',
        style: TextStyle(
          color: _blue,
          fontSize: 17,
          height: 1,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 33,
        height: 21,
        child: Stack(
          children: [
            _circle(0, const Color(0xFFEB001B)),
            _circle(12, const Color(0xE6F79E1B)),
          ],
        ),
      ),
    ],
  );

  static Widget _circle(final double left, final Color color) => Positioned(
    left: left,
    child: Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

/// Small " Pay" / "G Pay" badge next to the wallet's name.
class _WalletMark extends StatelessWidget {
  const _WalletMark({required this.apple});

  final bool apple;

  @override
  Widget build(BuildContext context) {
    // Google's own Google Pay mark, unchanged, as its brand rules ask.
    if (!apple) {
      return Image.asset(
        'assets/images/google_pay_mark.png',
        height: 28,
        semanticLabel: 'Google Pay',
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFF14213D)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          Icon(Icons.apple, size: 17, color: Colors.black),
          Text(
            'Pay',
            style: TextStyle(
              color: Colors.black,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
