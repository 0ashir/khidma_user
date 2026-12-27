import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

import 'quickServiceTexts.dart';

/// Calendar of the Quick Service form. One tap on a day chooses it.
class QsCalendarSheet extends StatefulWidget {
  const QsCalendarSheet({
    required this.first,
    required this.last,
    required this.selected,
    super.key,
  });

  /// Today in the service country, and the last day that can be booked.
  final DateTime first;
  final DateTime last;
  final DateTime selected;

  static Future<DateTime?> show(
    final BuildContext context, {
    required final DateTime first,
    required final DateTime last,
    required final DateTime selected,
  }) => showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surfacePrimary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (final _) =>
        QsCalendarSheet(first: first, last: last, selected: selected),
  );

  @override
  State<QsCalendarSheet> createState() => _QsCalendarSheetState();
}

class _QsCalendarSheetState extends State<QsCalendarSheet> {
  late DateTime _month = DateTime(widget.selected.year, widget.selected.month);

  bool get _hasPrevious =>
      _month.isAfter(DateTime(widget.first.year, widget.first.month));

  bool get _hasNext =>
      _month.isBefore(DateTime(widget.last.year, widget.last.month));

  void _move(final int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  /// The weeks of the month, without the ones that are completely over.
  List<List<DateTime>> _weeks(final int firstWeekday) {
    final int before = (_month.weekday % 7 - firstWeekday + 7) % 7;
    final DateTime end = DateTime(_month.year, _month.month + 1, 0);
    final List<List<DateTime>> weeks = [];
    for (int d = 1 - before; d <= end.day; d += 7) {
      final List<DateTime> week = [
        for (int i = 0; i < 7; i++) DateTime(_month.year, _month.month, d + i),
      ];
      final DateTime lastOfWeek = week.last.isAfter(end) ? end : week.last;
      if (!lastOfWeek.isBefore(widget.first)) weeks.add(week);
    }
    return weeks;
  }

  @override
  Widget build(final BuildContext context) {
    final MaterialLocalizations l = MaterialLocalizations.of(context);
    final int firstWeekday = l.firstDayOfWeekIndex;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.borderStrong,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      qsText(context, 'qsChooseDate'),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                    CustomText(
                      l.formatMonthYear(_month),
                      fontSize: 13,
                      color: context.colors.textSecondary,
                    ),
                  ],
                ),
              ),
              _arrow(
                Icons.chevron_left_rounded,
                l.previousMonthTooltip,
                _hasPrevious ? () => _move(-1) : null,
              ),
              const SizedBox(width: 8),
              _arrow(
                Icons.chevron_right_rounded,
                l.nextMonthTooltip,
                _hasNext ? () => _move(1) : null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: CustomText(
                      l.narrowWeekdays[(firstWeekday + i) % 7],
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (final week in _weeks(firstWeekday))
            Row(children: [for (final d in week) Expanded(child: _day(d, l))]),
          const SizedBox(height: 10),
          CustomText(
            qsFormat(context, 'qsBookAhead', {
              'd':
                  '${widget.last.day}/${widget.last.month}/${widget.last.year}',
            }),
            fontSize: 12,
            color: context.colors.textSecondary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _arrow(
    final IconData icon,
    final String tooltip,
    final VoidCallback? onTap,
  ) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: onTap == null
              ? context.colors.backgroundTertiary
              : context.colors.backgroundBrandSubtle,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: onTap == null
              ? context.colors.textDisabled
              : context.colors.backgroundBrand,
        ),
      ),
    ),
  );

  Widget _day(final DateTime day, final MaterialLocalizations l) {
    if (day.month != _month.month) return const SizedBox(height: 48);
    final bool enabled =
        !day.isBefore(widget.first) && !day.isAfter(widget.last);
    final bool selected = DateUtils.isSameDay(day, widget.selected);
    final bool today = DateUtils.isSameDay(day, widget.first);
    final Color brand = context.colors.backgroundBrand;
    return Semantics(
      button: enabled,
      enabled: enabled,
      selected: selected,
      label: l.formatFullDate(day),
      excludeSemantics: true,
      onTap: enabled ? () => Navigator.pop(context, day) : null,
      child: InkWell(
        onTap: enabled ? () => Navigator.pop(context, day) : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 44,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? brand
                : enabled
                ? context.colors.backgroundBrandSubtle
                : null,
            borderRadius: BorderRadius.circular(12),
            border: today && !selected ? Border.all(color: brand) : null,
          ),
          child: CustomText(
            '${day.day}',
            fontSize: 14,
            fontWeight: enabled ? FontWeight.w700 : FontWeight.w400,
            color: selected
                ? Colors.white
                : enabled
                ? context.colors.textPrimary
                : context.colors.textDisabled,
          ),
        ),
      ),
    );
  }
}
