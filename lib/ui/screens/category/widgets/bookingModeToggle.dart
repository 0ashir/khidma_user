import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

String _tr(
  final BuildContext context,
  final String key,
  final String fallback,
) {
  final String value = key.translate(context: context);
  return (value.isEmpty || value == key) ? fallback : value;
}

/// Asks for the scheduled date + time (shown above the provider list).
/// Returns true when one was chosen.
Future<bool> pickScheduledDateTime(final BuildContext context) async {
  final DateTime now = DateTime.now();
  // Scheduled bookings: from today up to 7 days ahead. Today's times still
  // respect each provider's minimum notice (checked by the server).
  final DateTime first = DateTime(now.year, now.month, now.day);
  final DateTime last = first.add(const Duration(days: 7));
  final DateTime? initialDate = BookingModeSelection.scheduledDate != null
      ? DateTime.tryParse(BookingModeSelection.scheduledDate!)
      : null;
  final DateTime? date = await showDatePicker(
    context: context,
    firstDate: first,
    lastDate: last,
    initialDate:
        initialDate != null &&
            !initialDate.isBefore(first) &&
            !initialDate.isAfter(last)
        ? initialDate
        : first,
    helpText: _tr(context, 'selectDate', 'Select date'),
  );
  if (date == null || !context.mounted) return false;

  TimeOfDay initialTime = const TimeOfDay(hour: 10, minute: 0);
  final String? previous = BookingModeSelection.scheduledTime;
  if (previous != null && previous.length >= 5) {
    initialTime = TimeOfDay(
      hour: int.tryParse(previous.substring(0, 2)) ?? initialTime.hour,
      minute: int.tryParse(previous.substring(3, 5)) ?? 0,
    );
  }
  final TimeOfDay? time = await showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: _tr(context, 'selectTime', 'Select time'),
  );
  if (time == null || !context.mounted) return false;

  final DateTime chosen = DateTime(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  );
  if (chosen.isBefore(now)) {
    UiUtils.showMessage(
      context,
      _tr(context, 'chooseFutureTime', 'Please choose a time in the future'),
      ToastificationType.warning,
    );
    return false;
  }
  BookingModeSelection.setScheduled(
    intl.DateFormat('yyyy-MM-dd').format(chosen),
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00',
  );
  return true;
}

/// ⚡ Instant | 📅 Scheduled switch above the provider list.
class BookingModeToggle extends StatelessWidget {
  const BookingModeToggle({required this.onChanged, super.key});

  /// Called after the mode (or the scheduled date/time) changed: refetch.
  final VoidCallback onChanged;

  @override
  Widget build(
    final BuildContext context,
  ) => ValueListenableBuilder<BookingMode?>(
    valueListenable: BookingModeSelection.mode,
    builder: (context, mode, _) {
      final bool scheduled = mode == BookingMode.scheduled;
      String scheduledLabel = _tr(context, 'scheduledLbl', 'Scheduled');
      if (scheduled &&
          BookingModeSelection.scheduledDate != null &&
          BookingModeSelection.scheduledTime != null) {
        try {
          final DateTime d = DateTime.parse(
            '${BookingModeSelection.scheduledDate} ${BookingModeSelection.scheduledTime}',
          );
          final String day = d.isToday()
              ? 'today'.translate(context: context)
              : intl.DateFormat(
                  'EEE d MMM',
                  isArabicApp(context) ? 'ar' : 'en',
                ).format(d);
          scheduledLabel =
              '$day, ${BookingModeSelection.scheduledTime!.formatTime()}';
        } catch (_) {}
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: CustomContainer(
          padding: const EdgeInsets.all(4),
          color: context.colors.surfacePrimary,
          borderRadius: 12,
          border: Border.all(color: context.colors.borderDefault),
          child: Row(
            children: [
              Expanded(
                child: _segment(
                  context,
                  selected: !scheduled,
                  icon: Icons.bolt_rounded,
                  label: _tr(context, 'instantLbl', 'Instant'),
                  onTap: () {
                    if (mode == BookingMode.instant) return;
                    BookingModeSelection.setInstant();
                    onChanged();
                  },
                ),
              ),
              const CustomSizedBox(width: 4),
              Expanded(
                child: _segment(
                  context,
                  selected: scheduled,
                  icon: Icons.calendar_month_rounded,
                  label: scheduledLabel,
                  trailing: scheduled ? Icons.edit_rounded : null,
                  onTap: () async {
                    if (await pickScheduledDateTime(context)) onChanged();
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _segment(
    final BuildContext context, {
    required final bool selected,
    required final IconData icon,
    required final String label,
    required final VoidCallback onTap,
    final IconData? trailing,
  }) => CustomInkWellContainer(
    onTap: onTap,
    borderRadius: BorderRadius.circular(9),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: selected ? context.colors.backgroundBrand : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 18,
            color: selected ? Colors.white : context.colors.iconPrimary,
          ),
          const CustomSizedBox(width: 6),
          Flexible(
            child: CustomText(
              label,
              maxLines: 1,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : context.colors.textPrimary,
            ),
          ),
          if (trailing != null) ...[
            const CustomSizedBox(width: 4),
            Icon(
              trailing,
              size: 14,
              color: selected ? Colors.white : context.colors.iconPrimary,
            ),
          ],
        ],
      ),
    ),
  );
}
