import 'package:flutter/material.dart';

import '../app/generalImports.dart';

String _label(BuildContext context, String key, String en, String ar) {
  final String v = key.translate(context: context);
  final bool isAr = isArabicApp(context);
  final bool missing = v.isEmpty || v == key;
  if (!missing && (!isAr || RegExp('[\u0600-\u06FF]').hasMatch(v))) {
    return v;
  }
  return isAr ? ar : en;
}

/// "Online Payment" label shown for card gateways (Stripe). Uses the
/// server's `onlinePayment` translation, falling back to built-in text.
String onlinePaymentLabel(BuildContext context) =>
    _label(context, 'onlinePayment', 'Online Payment', 'دفع أونلاين');

/// The language chosen in the app. `Localizations.localeOf` alone is not
/// enough: MaterialApp has no `supportedLocales`, so it always says English.
bool isArabicApp(final BuildContext context) =>
    AppLocalization.isArabicLanguageCode(
      Localizations.localeOf(context).languageCode,
    ) ||
    (Hive.isBoxOpen(HiveRepository.languageBoxKey) &&
        AppLocalization.isArabicLanguageCode(
          HiveRepository.getCurrentLanguage()?.languageCode ?? '',
        ));

/// Payment texts with a built-in version, so they show even when the server's
/// language file does not have the key yet.
String afsText(final BuildContext context, final String key) {
  final (String en, String ar) = _afsTexts[key]!;
  return _label(context, key, en, ar);
}

const Map<String, (String, String)> _afsTexts = {
  'paymentMethodTitle': ('Payment Method', 'طريقة الدفع'),
  'bankCard': ('Credit / Debit Card', 'بطاقة بنكية'),
  'bankCardBrands': ('Visa / Mastercard', 'فيزا / ماستركارد'),
  'googlePay': ('Google Pay', 'جوجل باي'),
  'fastSecurePayment': ('Fast and secure payment', 'دفع سريع وآمن'),
  'payAfterService': ('Pay After Service', 'الدفع عند انتهاء الخدمة'),
  'cashUponCompletion': ('Cash upon completion', 'نقداً'),
  'payNowButton': ('Pay now', 'ادفع الآن'),
  'paymentByAfs': (
    'Payment is processed securely by AFS',
    'تتم معالجة الدفع بأمان عبر AFS',
  ),
  'cardFormFailed': (
    'The payment form could not be loaded.',
    'تعذر تحميل نموذج الدفع.',
  ),
  'tryAgain': ('Try again', 'حاول مرة أخرى'),
  'goBack': ('Go back', 'رجوع'),
  'openingPayment': ('Opening payment…', 'جارٍ فتح صفحة الدفع…'),
  'processingPayment': (
    "Processing your payment. Please don't close the app.",
    'جارٍ معالجة الدفع. يرجى عدم إغلاق التطبيق.',
  ),
  'verifyPaymentTitle': ('Verify your payment', 'تأكيد عملية الدفع'),
  'bankConfirmNote': (
    'Your bank is asking you to confirm this payment',
    'يطلب منك البنك تأكيد عملية الدفع هذه',
  ),
  'checkCardDetails': (
    'Please check your card details.',
    'يرجى التحقق من بيانات البطاقة.',
  ),
  'cardNotAccepted': (
    "The payment didn't go through. Check your card details or use another card.",
    'لم تتم عملية الدفع. تحقق من بيانات البطاقة أو استخدم بطاقة أخرى.',
  ),
  'paymentLeft': (
    "Payment wasn't completed. You can try again or choose another payment method.",
    'لم يكتمل الدفع. يمكنك المحاولة مرة أخرى أو اختيار طريقة دفع أخرى.',
  ),
  'paymentStillChecking': (
    "We're still confirming your payment with the bank. Please don't pay again.",
    'ما زلنا نؤكد عملية الدفع مع البنك. يرجى عدم الدفع مرة أخرى.',
  ),
  'leavePaymentTitle': ('Leave payment?', 'مغادرة صفحة الدفع؟'),
  'leavePaymentMessage': (
    "If you leave now, your payment may not be completed.",
    'إذا غادرت الآن فقد لا تكتمل عملية الدفع.',
  ),
  'stayHere': ('Stay', 'البقاء'),
  'leave': ('Leave', 'مغادرة'),
};

/// "Cash Payment" label for cash (cod) payments.
String cashPaymentLabel(BuildContext context) =>
    _label(context, 'cashPayment', 'Cash Payment', 'الدفع نقداً');

/// Label for a raw payment method code; null when it's neither cash nor card.
String? paymentMethodLabel(BuildContext context, String? method) {
  switch ((method ?? '').trim().toLowerCase()) {
    case 'cod':
    case 'cash':
      return cashPaymentLabel(context);
    case 'stripe':
    case 'afs':
    case 'paymentonline':
      return onlinePaymentLabel(context);
  }
  return null;
}

/// Add-on texts with a built-in version, like [afsText].
String addonText(final BuildContext context, final String key) {
  final (String en, String ar) = _addonTexts[key]!;
  return _label(context, key, en, ar);
}

const Map<String, (String, String)> _addonTexts = {
  'vehicle': ('Vehicle', 'المركبة'),
  'addons': ('Add-ons', 'الإضافات'),
  'addonsSelected': ('selected', 'مختارة'),
  'servicesTotal': ('Services Total', 'إجمالي الخدمات'),
  'addonsTotal': ('Add-ons Total', 'إجمالي الإضافات'),
  'addonExtraMinutes': ('min', 'دقيقة'),
  'addonNotSaved': (
    'The add-on could not be saved. Please try again.',
    'تعذر حفظ الإضافة. يرجى المحاولة مرة أخرى.',
  ),
};
