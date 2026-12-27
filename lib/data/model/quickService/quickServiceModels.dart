// Ladies Cleaning – Quick Service: one request goes to every nearby company and
// the first company to accept takes the whole job.

int _int(final dynamic v, [final int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

double _double(final dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

String _str(final dynamic v) => v?.toString() ?? '';

class QuickServiceConfig {
  QuickServiceConfig({
    required this.categoryId,
    required this.currencySymbol,
    required this.decimals,
    required this.rateWithout,
    required this.rateWith,
    required this.minHours,
    required this.maxHours,
    required this.maxCleaners,
    required this.searchSeconds,
    required this.dayStart,
    required this.dayEnd,
    required this.daysAhead,
    this.minLeadMinutes = 30,
    required this.today,
    required this.nowTime,
    this.activeRequest,
  });

  factory QuickServiceConfig.fromJson(final Map<String, dynamic> j) =>
      QuickServiceConfig(
        categoryId: _str(j['category_id']),
        currencySymbol: _str(j['currency_symbol']),
        decimals: _int(j['currency_decimal_places'], 2),
        rateWithout: _double(j['rate_without_materials']),
        rateWith: _double(j['rate_with_materials']),
        minHours: _int(j['min_hours'], 2),
        maxHours: _int(j['max_hours'], 8),
        maxCleaners: _int(j['max_cleaners'], 4),
        searchSeconds: _int(j['search_seconds'], 180),
        dayStart: _str(j['day_start']).isEmpty ? '08:00' : _str(j['day_start']),
        dayEnd: _str(j['day_end']).isEmpty ? '20:00' : _str(j['day_end']),
        daysAhead: _int(j['days_ahead'], 7),
        minLeadMinutes: _int(j['min_lead_minutes'], 30),
        today: DateTime.tryParse(_str(j['today'])) ?? DateTime.now(),
        nowTime: _str(j['now_time']),
        activeRequest: j['active_request'] is Map
            ? QuickServiceRequest.fromJson(
                Map<String, dynamic>.from(j['active_request'] as Map),
              )
            : null,
      );

  final String categoryId;
  final String currencySymbol;
  final int decimals;
  final double rateWithout;
  final double rateWith;
  final int minHours;
  final int maxHours;
  final int maxCleaners;
  final int searchSeconds;
  final String dayStart;
  final String dayEnd;
  final int daysAhead;

  /// Earliest start = now + this (admin, per country).
  final int minLeadMinutes;

  /// Today in the service country (not the phone's time zone).
  final DateTime today;
  final String nowTime;
  final QuickServiceRequest? activeRequest;

  double rate(final bool withMaterials) =>
      withMaterials ? rateWith : rateWithout;

  String money(final double amount) =>
      '$currencySymbol ${amount.toStringAsFixed(decimals)}';
}

class QuickServiceQuote {
  QuickServiceQuote({
    required this.rate,
    required this.subtotal,
    required this.taxAmount,
    required this.taxPercentage,
    required this.feesTotal,
    required this.fees,
    required this.total,
  });

  factory QuickServiceQuote.fromJson(final Map<String, dynamic> j) =>
      QuickServiceQuote(
        rate: _double(j['rate']),
        subtotal: _double(j['subtotal']),
        taxAmount: _double(j['tax_amount']),
        taxPercentage: _double(j['tax_percentage']),
        feesTotal: _double(j['fees_total']),
        fees: [
          for (final f in (j['fees'] as List? ?? const []))
            if (f is Map)
              MapEntry<String, double>(_str(f['title']), _double(f['amount'])),
        ],
        total: _double(j['total']),
      );

  final double rate;
  final double subtotal;
  final double taxAmount;
  final double taxPercentage;
  final double feesTotal;
  final List<MapEntry<String, double>> fees;
  final double total;
}

class QuickServiceCompany {
  QuickServiceCompany({
    required this.id,
    required this.name,
    required this.rating,
    required this.ratings,
    required this.image,
    required this.phone,
  });

  factory QuickServiceCompany.fromJson(final Map<String, dynamic> j) =>
      QuickServiceCompany(
        id: _str(j['id']),
        name: _str(j['name']),
        rating: _double(j['rating']),
        ratings: _int(j['number_of_ratings']),
        image: _str(j['image']),
        phone: _str(j['phone']),
      );

  final String id;
  final String name;
  final double rating;
  final int ratings;
  final String image;
  final String phone;
}

class QuickServiceRequest {
  QuickServiceRequest({
    required this.id,
    required this.status,
    required this.cleaners,
    required this.hours,
    required this.withMaterials,
    required this.bookingType,
    required this.date,
    required this.time,
    required this.paymentMethod,
    required this.rate,
    required this.subtotal,
    required this.taxAmount,
    required this.feesTotal,
    required this.total,
    required this.currencySymbol,
    required this.secondsLeft,
    this.orderId,
    this.paymentStatus,
    this.company,
    this.message,
  });

  factory QuickServiceRequest.fromJson(final Map<String, dynamic> j) =>
      QuickServiceRequest(
        id: _str(j['id']),
        status: _str(j['status']),
        cleaners: _int(j['cleaners']),
        hours: _int(j['hours']),
        withMaterials: _int(j['with_materials']) == 1,
        bookingType: _str(j['booking_type']),
        date: _str(j['date']),
        time: _str(j['time']),
        paymentMethod: _str(j['payment_method']),
        rate: _double(j['rate']),
        subtotal: _double(j['subtotal']),
        taxAmount: _double(j['tax_amount']),
        feesTotal: _double(j['fees_total']),
        total: _double(j['total']),
        currencySymbol: _str(j['currency_symbol']),
        secondsLeft: _int(j['seconds_left']),
        orderId: j['order_id'] == null ? null : _str(j['order_id']),
        paymentStatus: j['payment_status'] == null
            ? null
            : _int(j['payment_status']),
        company: j['company'] is Map
            ? QuickServiceCompany.fromJson(
                Map<String, dynamic>.from(j['company'] as Map),
              )
            : null,
        message: j['message']?.toString(),
      );

  /// The server found no company for this time, so nothing was sent.
  factory QuickServiceRequest.noMatch(final String message) =>
      QuickServiceRequest(
        id: '',
        status: 'no_match',
        cleaners: 0,
        hours: 0,
        withMaterials: false,
        bookingType: '',
        date: '',
        time: '',
        paymentMethod: '',
        rate: 0,
        subtotal: 0,
        taxAmount: 0,
        feesTotal: 0,
        total: 0,
        currencySymbol: '',
        secondsLeft: 0,
        message: message,
      );

  final String id;

  /// searching, accepted, expired, cancelled (or no_match from the app).
  final String status;
  final int cleaners;
  final int hours;
  final bool withMaterials;
  final String bookingType;
  final String date;
  final String time;
  final String paymentMethod;
  final double rate;
  final double subtotal;
  final double taxAmount;
  final double feesTotal;
  final double total;
  final String currencySymbol;
  final int secondsLeft;
  final String? orderId;

  /// 1 = paid. Null until a company accepts.
  final int? paymentStatus;
  final QuickServiceCompany? company;
  final String? message;

  bool get isSearching => status == 'searching';
  bool get isAccepted => status == 'accepted';
  bool get isCash => paymentMethod == 'cod';
  bool get needsPayment => isAccepted && !isCash && paymentStatus != 1;

  String money(final double amount) =>
      '$currencySymbol ${amount.toStringAsFixed(2)}';
}

/// What a booking of the bookings list knows about its Quick Service request.
class QuickServiceBookingInfo {
  QuickServiceBookingInfo({
    required this.cleaners,
    required this.hours,
    required this.withMaterials,
  });

  static QuickServiceBookingInfo? tryParse(final dynamic j) {
    if (j is! Map) return null;
    return QuickServiceBookingInfo(
      cleaners: _int(j['cleaners']),
      hours: _int(j['hours']),
      withMaterials: _int(j['with_materials']) == 1,
    );
  }

  final int cleaners;
  final int hours;
  final bool withMaterials;
}
