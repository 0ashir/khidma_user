import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Quick Service texts. The server's language file wins when it has the key;
/// the built-in English/Arabic is used until it does.
String qsText(final BuildContext context, final String key) {
  final (String en, String ar) = _texts[key] ?? (key, key);
  final String v = key.translate(context: context);
  final bool isAr = isArabicApp(context);
  final bool missing = v.isEmpty || v == key;
  if (!missing && (!isAr || RegExp('[\u0600-\u06FF]').hasMatch(v))) return v;
  return isAr ? ar : en;
}

/// [qsText] with `{n}` style values filled in.
String qsFormat(
  final BuildContext context,
  final String key,
  final Map<String, Object> values,
) {
  String text = qsText(context, key);
  values.forEach((final k, final v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}

/// "14:30" as ("2:30", "PM"), or ("2:30", "م") in Arabic.
(String, String) qsTimeParts(final BuildContext context, final String hhmm) {
  final List<String> p = hhmm.split(':');
  final int h = (int.tryParse(p.first) ?? 0) % 24;
  final String m = p.length > 1 ? p[1].padLeft(2, '0') : '00';
  final bool am = h < 12;
  return (
    '${h % 12 == 0 ? 12 : h % 12}:$m',
    isArabicApp(context) ? (am ? 'ص' : 'م') : (am ? 'AM' : 'PM'),
  );
}

/// "14:30" as "2:30 PM".
String qsTime(final BuildContext context, final String hhmm) {
  final (String time, String half) = qsTimeParts(context, hhmm);
  return '$time $half';
}

const Map<String, (String, String)> _texts = {
  'qsTitle': ('Ladies Cleaning – Quick Service', 'تنظيف بأيدٍ نسائية – خدمة سريعة'),
  'qsShortTitle': ('Quick Service', 'خدمة سريعة'),
  'qsTag': ('QUICK SERVICE', 'خدمة سريعة'),
  'qsEntryTitle': ('Book cleaners in minutes', 'احجزي عاملات نظافة خلال دقائق'),
  'qsEntryBody': (
    'Tell us how many cleaners and hours. The first available company takes your booking.',
    'حدّدي عدد العاملات والساعات، وأول شركة متاحة تستلم حجزك.',
  ),
  'qsEntryFrom': ('From {price} / cleaner / hour', 'ابتداءً من {price} للعاملة في الساعة'),
  'qsBookNow': ('Book now', 'احجزي الآن'),
  'qsResume': ('You have a request in progress', 'لديك طلب قيد التنفيذ'),
  'qsResumeOpen': ('Open', 'فتح'),
  'qsHowMany': ('How many cleaners?', 'كم عاملة تحتاجين؟'),
  'qsCleaners': ('cleaners', 'عاملات'),
  'qsCleaner': ('cleaner', 'عاملة'),
  'qsHowLong': ('How many hours?', 'كم ساعة؟'),
  'qsHoursShort': ('hrs', 'ساعات'),
  'qsMinHours': ('Minimum {n} hours', 'الحد الأدنى {n} ساعات'),
  'qsMaterials': ('Cleaning materials', 'مواد التنظيف'),
  'qsKitTitle': ('Which materials will the provider bring?', 'ما المواد التي سيحضرها مقدم الخدمة؟'),
  'qsKitHeadline': ('Book your home cleaning with the', 'احجز تنظيف منزلك مع'),
  'qsKitName': ('Khidma Plus Cleaning Kit', 'عدة تنظيف خدمة بلس'),
  'qsKitProducts': ('Cleaning Products', 'منتجات التنظيف'),
  'qsKitEquipment': ('Cleaning Equipment', 'معدات التنظيف'),
  'qsKitFloor': ('Floor cleaner', 'منظف الأرضيات'),
  'qsKitMultipurpose': ('Multipurpose cleaner', 'منظف متعدد الاستخدامات'),
  'qsKitKitchen': ('Kitchen cleaner', 'منظف المطبخ'),
  'qsKitBathroom': ('Bathroom cleaner', 'منظف الحمام'),
  'qsKitToilet': ('Toilet cleaner', 'منظف المرحاض'),
  'qsKitGlass': ('Glass cleaner', 'منظف الزجاج'),
  'qsKitVacuum': ('Vacuum cleaner', 'مكنسة كهربائية'),
  'qsKitMop': ('Mop', 'ممسحة'),
  'qsKitBucket': ('Bucket & spinner', 'دلو وعصارة'),
  'qsKitMicrofiber': ('Microfiber cloth', 'قماش مايكروفايبر'),
  'qsKitSponge': ('Sponge cloth', 'قماش إسفنجي'),
  'qsKitScouring': ('Scouring pad', 'ليفة جلي'),
  'qsWithout': ('Without materials', 'بدون مواد'),
  'qsWithoutHint': ('You provide the supplies', 'أنتِ توفّرين المواد'),
  'qsWith': ('With materials', 'مع المواد'),
  'qsWithHint': ('Cleaners bring everything', 'العاملات يحضرن كل شيء'),
  'qsPerHour': ('/ cleaner / hr', '/ عاملة / ساعة'),
  'qsWhen': ('When?', 'متى؟'),
  'qsNow': ('Now', 'الآن'),
  'qsNowHint': ('As soon as possible', 'في أقرب وقت'),
  'qsSchedule': ('Schedule', 'موعد لاحق'),
  'qsScheduleHint': ('Pick a day and time', 'اختاري اليوم والوقت'),
  'qsToday': ('Today', 'اليوم'),
  'qsTomorrow': ('Tomorrow', 'غداً'),
  'qsPickTime': ('Start time', 'وقت البدء'),
  'qsChooseDate': ('Choose a date', 'اختاري التاريخ'),
  'qsBookAhead': ('You can book up to {d}', 'يمكنكِ الحجز حتى {d}'),
  'qsMorning': ('Morning', 'صباحاً'),
  'qsAfternoon': ('Afternoon', 'ظهراً'),
  'qsEvening': ('Evening', 'مساءً'),
  'qsServiceTime': ('Service time', 'وقت الخدمة'),
  'qsHoursOfCleaning': ('{n} hours of cleaning', '{n} ساعات تنظيف'),
  'qsNoFreeTimes': (
    'No start times are available on this day. Please choose another date.',
    'لا توجد أوقات متاحة في هذا اليوم. يرجى اختيار تاريخ آخر.',
  ),
  'qsNoTimesLeft': ('No start times left on this day.', 'لا توجد أوقات متاحة في هذا اليوم.'),
  'qsWhere': ('Where?', 'أين؟'),
  'qsChooseAddress': ('Choose an address', 'اختاري عنواناً'),
  'qsAddAddress': ('Add a new address', 'إضافة عنوان جديد'),
  'qsNoAddress': ('Add an address to continue', 'أضيفي عنواناً للمتابعة'),
  'qsChange': ('Change', 'تغيير'),
  'qsNotes': ('Notes for the cleaners (optional)', 'ملاحظات للعاملات (اختياري)'),
  'qsNotesHint': ('e.g. 2-bedroom flat, focus on kitchen', 'مثال: شقة غرفتين، التركيز على المطبخ'),
  'qsPriceNote': (
    'Any VAT and fees are shown before you confirm.',
    'ستظهر الضريبة والرسوم إن وجدت قبل التأكيد.',
  ),
  'qsTotalExclVat': ('Total (excl. VAT)', 'الإجمالي (غير شامل الضريبة)'),
  'qsContinue': ('Continue', 'متابعة'),
  'qsReview': ('Review request', 'مراجعة الطلب'),
  'qsService': ('Service', 'الخدمة'),
  'qsDateTime': ('Date & time', 'التاريخ والوقت'),
  'qsAsap': ('Now (as soon as possible)', 'الآن (في أقرب وقت)'),
  'qsAddress': ('Address', 'العنوان'),
  'qsPriceDetails': ('Price details', 'تفاصيل السعر'),
  'qsSubtotalLine': ('{c} × {h} hrs × {r}', '{c} × {h} ساعات × {r}'),
  'qsVat': ('VAT', 'ضريبة القيمة المضافة'),
  'qsFees': ('Service fees', 'رسوم الخدمة'),
  'qsTotal': ('Total', 'الإجمالي'),
  'qsPayment': ('Payment', 'الدفع'),
  'qsPayAfterAccept': (
    'You pay only after a company accepts your request.',
    'لن تدفعي إلا بعد أن تقبل شركةٌ طلبك.',
  ),
  'qsConfirmRequest': ('Confirm request', 'تأكيد الطلب'),
  'qsSearchingTitle': ('Finding your cleaners…', 'جارٍ البحث عن عاملات…'),
  'qsSearchingBody': (
    'We sent your request to nearby cleaning companies. The first one to accept gets your booking.',
    'أرسلنا طلبك إلى شركات التنظيف القريبة. أول شركة تقبل تحصل على الحجز.',
  ),
  'qsTimeLeft': ('Time left', 'الوقت المتبقي'),
  'qsCancelRequest': ('Cancel request', 'إلغاء الطلب'),
  'qsCancelAsk': ('Cancel this request?', 'إلغاء هذا الطلب؟'),
  'qsCancelAskBody': (
    'The companies will no longer see it.',
    'لن تتمكن الشركات من رؤيته بعد الآن.',
  ),
  'qsKeepWaiting': ('Keep waiting', 'متابعة الانتظار'),
  'qsYesCancel': ('Yes, cancel', 'نعم، إلغاء'),
  'qsConfirmedTitle': ('Booking confirmed!', 'تم تأكيد الحجز!'),
  'qsConfirmedBody': ('{company} accepted your request.', 'قبلت {company} طلبك.'),
  'qsBookingNo': ('Booking #{id}', 'حجز رقم {id}'),
  'qsViewBooking': ('View booking', 'عرض الحجز'),
  'qsPayNow': ('Pay {amount} now', 'ادفعي {amount} الآن'),
  'qsPayToConfirm': (
    'Complete the payment to secure your cleaners.',
    'أكملي الدفع لتأكيد العاملات.',
  ),
  'qsPaid': ('Paid', 'مدفوع'),
  'qsPayCash': ('Pay in cash after the service', 'الدفع نقداً بعد الخدمة'),
  'qsNoMatchTitle': ('No cleaners available', 'لا تتوفر عاملات'),
  'qsNoMatchBody': (
    'No company could take this request right now. Try another time or fewer cleaners.',
    'لم تتمكن أي شركة من قبول هذا الطلب الآن. جرّبي وقتاً آخر أو عدداً أقل من العاملات.',
  ),
  'qsTryAgain': ('Try again', 'حاولي مرة أخرى'),
  'qsChangeTime': ('Change time', 'تغيير الوقت'),
  'qsCancelledTitle': ('Request cancelled', 'تم إلغاء الطلب'),
  'qsCancelledBody': ('You cancelled this request.', 'لقد ألغيتِ هذا الطلب.'),
  'qsBackHome': ('Back to home', 'العودة للرئيسية'),
  'qsWithMaterialsShort': ('with materials', 'مع المواد'),
  'qsWithoutMaterialsShort': ('no materials', 'بدون مواد'),
  'qsSummaryLine': ('{c} {cleaners} · {h} hrs · {m}', '{c} {cleaners} · {h} ساعات · {m}'),
  'qsNotAvailable': (
    'Quick Service is not available at this address.',
    'الخدمة السريعة غير متاحة في هذا العنوان.',
  ),
  'qsNotInAreaTitle': ('Not available in your area', 'غير متاحة في منطقتك'),
  'qsNotInAreaBody': (
    'Quick Service is not available at your chosen location. You can choose another location on the home page.',
    'الخدمة السريعة غير متاحة في الموقع الذي اخترتِه. يمكنكِ اختيار موقع آخر من الصفحة الرئيسية.',
  ),
  'qsLoadFailedTitle': ('Could not load', 'تعذّر التحميل'),
  'qsLoadFailedBody': (
    'Please check your internet connection and try again.',
    'يرجى التحقق من اتصال الإنترنت ثم المحاولة مرة أخرى.',
  ),
  'qsRebookHint': (
    'Book again from Quick Service.',
    'احجزي مرة أخرى من الخدمة السريعة.',
  ),
};
