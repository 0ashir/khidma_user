import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

import 'paymentMethodSelector.dart';

/// Same look as the card page in `app/Views/afs/payment_page.php`, which is
/// what customers get. Change both together. Customers see this copy only
/// blurred, over the real form while it is paid ([filled]).
class AfsCardFormPreview extends StatefulWidget {
  const AfsCardFormPreview({this.filled = false, super.key});

  /// Draws the fields as dark as typed text.
  final bool filled;

  @override
  State<AfsCardFormPreview> createState() => _AfsCardFormPreviewState();
}

class _AfsCardFormPreviewState extends State<AfsCardFormPreview> {
  static const Color _ink = Color(0xFF14213D);
  static const Color _blue = Color(0xFF1438F5);
  bool _cvvHelp = false;

  @override
  Widget build(final BuildContext context) {
    final bool ar = isArabicApp(context);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: afsPanelColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(
            ar ? 'رقم البطاقة' : 'Card Number',
            '1234 5678 9012 3456',
            Icons.credit_card_outlined,
            formatter: const _Grouped(16, 4, ' '),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  ar ? 'تاريخ الانتهاء' : 'Expiry Date',
                  'MM / YY',
                  Icons.calendar_today_outlined,
                  formatter: const _Grouped(4, 2, ' / '),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _field(
                  ar ? 'رمز الأمان (CVV)' : 'CVV',
                  '123',
                  Icons.shield_outlined,
                  formatter: const _Grouped(3, 3, ''),
                  hidden: true,
                  onInfo: () => setState(() => _cvvHelp = !_cvvHelp),
                  help: _cvvHelp
                      ? ar
                            ? 'آخر 3 أرقام على ظهر البطاقة'
                            : 'The last 3 digits on the back of your card'
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _field(
            ar ? 'اسم حامل البطاقة' : 'Cardholder Name',
            ar ? 'كما هو على البطاقة' : 'Name on Card',
            Icons.person_outline,
          ),
        ],
      ),
    );
  }

  Widget _field(
    final String label,
    final String hint,
    final IconData icon, {
    final TextInputFormatter? formatter,
    final bool hidden = false,
    final VoidCallback? onInfo,
    final String? help,
  }) {
    final bool digits = formatter != null;
    final bool ar = isArabicApp(context);
    OutlineInputBorder border(final Color color, final double width) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (onInfo != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onInfo,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Icons.info_outline, color: _ink, size: 15),
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 42,
          child: TextField(
            // Card digits read left to right, also in Arabic.
            textDirection: digits ? TextDirection.ltr : null,
            textAlign: digits && ar ? TextAlign.right : TextAlign.start,
            keyboardType: digits ? TextInputType.number : TextInputType.name,
            inputFormatters: [?formatter],
            obscureText: hidden,
            enableSuggestions: false,
            autocorrect: false,
            style: const TextStyle(color: _ink, fontSize: 15),
            decoration: InputDecoration(
              hintText: hint,
              hintTextDirection: digits ? TextDirection.ltr : null,
              hintStyle: TextStyle(
                color: widget.filled ? _ink : const Color(0xFF9AA5BD),
                fontSize: 14,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              suffixIcon: Icon(icon, color: const Color(0xFF4A5570), size: 20),
              enabledBorder: border(const Color(0xFFC3CDE4), 1),
              focusedBorder: border(_blue, 1.4),
            ),
          ),
        ),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              help,
              style: const TextStyle(color: Color(0xFF6B7690), fontSize: 11),
            ),
          ),
      ],
    );
  }
}

/// Keeps digits only and puts [separator] after every [group] of them.
class _Grouped extends TextInputFormatter {
  const _Grouped(this.max, this.group, this.separator);

  final int max;
  final int group;
  final String separator;

  @override
  TextEditingValue formatEditUpdate(
    final TextEditingValue oldValue,
    final TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > max) digits = digits.substring(0, max);
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && i % group == 0) out.write(separator);
      out.write(digits[i]);
    }
    return TextEditingValue(
      text: out.toString(),
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}
