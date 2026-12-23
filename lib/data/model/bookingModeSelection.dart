import 'package:flutter/foundation.dart';

/// ⚡ Instant / 📅 Scheduled choice made on the category providers page.
/// It stays the same for the rest of the booking (checkout reads it).
enum BookingMode { instant, scheduled }

extension BookingModeApi on BookingMode {
  String get apiValue => this == BookingMode.instant ? 'instant' : 'scheduled';
}

/// Availability the server returned for one provider in the chosen mode.
class ProviderBookingAvailability {
  const ProviderBookingAvailability({
    required this.mode,
    this.serviceMode,
    this.etaMin,
    this.etaMax,
    this.distanceKm,
    this.slotDate,
    this.slotTime,
    this.isNextAvailable = false,
    this.status,
    this.opensDate,
    this.opensTime,
  });

  /// Next-available only: 'busy' or 'closed' (null from an older server).
  final String? status;

  /// Closed only: when the provider opens next (provider-local).
  final String? opensDate;
  final String? opensTime;

  bool get isBusy => isNextAvailable && status == 'busy';
  bool get isClosed => isNextAvailable && status == 'closed';

  /// First free scheduled slot from tomorrow (shown when nobody can come now).
  final bool isNextAvailable;

  final BookingMode mode;

  /// Instant only: doorstep (technician travels) or at_store (customer goes).
  final String? serviceMode;
  final int? etaMin;
  final int? etaMax;
  final String? distanceKm;

  /// Slot the booking will use (provider-local yyyy-MM-dd / HH:mm:ss).
  final String? slotDate;
  final String? slotTime;

  bool get isAtStore => serviceMode == 'at_store';
  bool get hasEta => etaMin != null && etaMax != null;

  static ProviderBookingAvailability? fromJson(
    final String? bookingMode,
    final Object? json,
  ) {
    if (json is! Map ||
        !const ['instant', 'scheduled', 'next_available'].contains(bookingMode))
      return null;
    return ProviderBookingAvailability(
      mode: bookingMode == 'instant'
          ? BookingMode.instant
          : BookingMode.scheduled,
      isNextAvailable: bookingMode == 'next_available',
      serviceMode: json['mode']?.toString(),
      etaMin: int.tryParse(json['eta_min']?.toString() ?? ''),
      etaMax: int.tryParse(json['eta_max']?.toString() ?? ''),
      distanceKm: json['distance_km']?.toString(),
      slotDate: json['slot_date']?.toString(),
      slotTime: json['slot_time']?.toString(),
      status: json['status']?.toString(),
      opensDate: json['opens_date']?.toString(),
      opensTime: json['opens_time']?.toString(),
    );
  }
}

class BookingModeSelection {
  BookingModeSelection._();

  /// Null = not chosen (booking started elsewhere): the old flow is used.
  static final ValueNotifier<BookingMode?> mode = ValueNotifier<BookingMode?>(
    null,
  );

  /// Scheduled: date (yyyy-MM-dd) and time (HH:mm:ss) picked above the list.
  static String? scheduledDate;
  static String? scheduledTime;

  /// Slot each listed provider offered for the chosen time (provider id => [date, time]).
  static final Map<String, List<String>> _providerSlots = {};

  static void setInstant() {
    mode.value = BookingMode.instant;
  }

  static void setScheduled(final String date, final String time) {
    scheduledDate = date;
    scheduledTime = time;
    mode.value = BookingMode.scheduled;
  }

  static void rememberSlot(
    final String providerId,
    final ProviderBookingAvailability? a,
  ) {
    if (a == null ||
        a.mode != BookingMode.scheduled ||
        a.slotDate == null ||
        a.slotTime == null)
      return;
    _providerSlots[providerId] = [a.slotDate!, a.slotTime!];
  }

  /// Scheduled slot to pre-fill in checkout for [providerId], if any.
  static List<String>? scheduledSlotFor(final String providerId) {
    if (mode.value != BookingMode.scheduled) return null;
    return _providerSlots[providerId] ??
        (scheduledDate != null && scheduledTime != null
            ? [scheduledDate!, scheduledTime!]
            : null);
  }

  static void clear() {
    mode.value = null;
    scheduledDate = null;
    scheduledTime = null;
    _providerSlots.clear();
  }
}
