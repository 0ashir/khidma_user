import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// The payment choices shown during checkout and later booking payments.
class PaymentMethodSelector extends StatelessWidget {
  const PaymentMethodSelector({
    required this.methods,
    required this.selectedMethod,
    required this.onSelected,
    this.title,
    super.key,
  });

  final List<Map<String, dynamic>> methods;
  final String? selectedMethod;
  final ValueChanged<String> onSelected;
  final String? title;

  String _paymentText(BuildContext context, String key, String fallback) {
    final translated = key.translate(context: context);
    return translated == key || translated.isEmpty ? fallback : translated;
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF1438F5);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.colors.surfacePrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.borderDefault),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.credit_card_outlined, color: blue, size: 19),
              const SizedBox(width: 8),
              Text(
                title ?? _paymentText(context, 'choosePaymentMethod', 'Choose Payment Method'),
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ...methods.map((method) {
            final type = (method['paymentType'] ?? '').toString();
            final isSelected = selectedMethod == type;
            final isCash = type == 'cod';
            final isCard = const [
              'stripe',
              'razorpay',
              'cashfree',
            ].contains(type);
            final methodTitle = (method['title'] ?? '').toString();
            final title = isCash
                ? cashPaymentLabel(context)
                : isCard
                ? _paymentText(context, 'creditDebitCard', 'Credit / Debit Card')
                : methodTitle.trim().toLowerCase() == 'apple pay'
                ? _paymentText(context, 'applePay', 'Apple Pay')
                : methodTitle;
            final description = isCash
                ? _paymentText(context, 
                    'payAtServiceDescription',
                    'Pay in cash upon service completion',
                  )
                : isCard
                ? _paymentText(context, 'acceptedCards', 'Visa, Mastercard, AMEX')
                : (method['description'] ?? '').toString().translate(
                    context: context,
                  );
            return Padding(
              padding: const EdgeInsets.only(top: 3),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () {
                  onSelected(type);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFF0F2FF)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isSelected ? blue : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? blue
                                : context.colors.textSecondary,
                            width: 1.4,
                          ),
                        ),
                        child: isSelected
                            ? Center(
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 13,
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
                                  fontSize: 10,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (isCash)
                        Icon(
                          Icons.payments_outlined,
                          color: context.colors.textSecondary,
                          size: 22,
                        )
                      else if (isCard)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'VISA',
                              style: TextStyle(
                                color: blue,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const SizedBox(width: 7),
                            SizedBox(
                              width: 24,
                              height: 15,
                              child: Stack(
                                children: [
                                  Container(
                                    width: 15,
                                    height: 15,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEB001B),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Positioned(
                                    left: 9,
                                    child: Container(
                                      width: 15,
                                      height: 15,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFF79E1B),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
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
          }),
        ],
      ),
    );
  }

}
