import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shows the store's own rating popup after a booking is completed.
/// Asks at most once per booking and once every 30 days; iOS also limits
/// the popup to 3 times a year and may decide not to show it.
class RatingPrompt {
  static const _lastAskKey = 'ratingPromptLastAsk';
  static const _askedBookingsKey = 'ratingPromptAskedBookings';
  static final Set<String> _seenThisRun = {};

  static Future<void> maybeAsk({String? bookingId, String? status}) async {
    if (status != 'completed' || bookingId == null || bookingId.isEmpty) return;
    if (!_seenThisRun.add(bookingId)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final asked = prefs.getStringList(_askedBookingsKey) ?? [];
      if (asked.contains(bookingId)) return;
      final last = prefs.getInt(_lastAskKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < const Duration(days: 30).inMilliseconds) return;
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      // Let the screen settle so the popup doesn't interrupt navigation.
      await Future<void>.delayed(const Duration(seconds: 2));
      await review.requestReview();
      await prefs.setInt(_lastAskKey, now);
      await prefs.setStringList(_askedBookingsKey, [...asked, bookingId].take(50).toList());
    } catch (_) {}
  }
}
