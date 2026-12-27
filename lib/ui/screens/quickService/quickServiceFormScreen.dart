import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';
import 'package:e_demand/data/repository/quickServiceRepository.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:e_demand/ui/screens/checkout/widgets/checkoutBillDetailsCard.dart';
import 'package:e_demand/ui/screens/checkout/widgets/paymentMethodSelector.dart';
import 'quickServiceCalendar.dart';
import 'quickServiceGateScreen.dart';
import 'quickServicePayment.dart';
import 'quickServiceStatusScreen.dart';
import 'quickServiceTexts.dart';
import 'quickServiceWidgets.dart';

/// Ladies Cleaning – Quick Service request form: cleaners, hours, materials,
/// when and where. "Continue" opens the review with price and payment.
class QuickServiceFormScreen extends StatefulWidget {
  const QuickServiceFormScreen({required this.config, super.key});

  final QuickServiceConfig config;

  static Route route(final QuickServiceConfig config) => CupertinoPageRoute(
    builder: (final _) => QuickServiceFormScreen(config: config),
  );

  /// Loads the settings for the customer's location and opens the form, or
  /// the request still in progress.
  static Future<void> open(final BuildContext context) async {
    try {
      final QuickServiceConfig? config = await QuickServiceRepository()
          .config(
            latitude: HiveRepository.getLatitude,
            longitude: HiveRepository.getLongitude,
          );
      if (!context.mounted) return;
      if (config == null) {
        UiUtils.showMessage(
          context,
          qsText(context, 'qsNotAvailable'),
          ToastificationType.info,
        );
        return;
      }
      if (config.activeRequest != null) {
        await Navigator.push(
          context,
          QuickServiceStatusScreen.route(config.activeRequest!.id),
        );
        return;
      }
      await Navigator.push(context, route(config));
    } catch (e) {
      if (context.mounted) {
        UiUtils.showMessage(context, e.toString(), ToastificationType.error);
      }
    }
  }

  /// Opens Quick Service when [categoryId] is its category (hourly maids).
  /// Returns false when the normal category page should open.
  static Future<bool> openIfQuickCategory(
    final BuildContext context,
    final String? categoryId,
  ) async {
    if ((categoryId ?? '').isEmpty ||
        categoryId != HiveRepository.quickServiceCategoryId) {
      return false;
    }
    return await Navigator.push(
          context,
          QuickServiceGateScreen.route(categoryId!),
        ) ??
        true;
  }

  @override
  State<QuickServiceFormScreen> createState() => _QuickServiceFormScreenState();
}

/// Part of the day whose start times are shown.
enum _Period {
  morning('qsMorning', Icons.wb_twilight_rounded),
  afternoon('qsAfternoon', Icons.wb_sunny_outlined),
  evening('qsEvening', Icons.nightlight_outlined);

  const _Period(this.textKey, this.icon);

  final String textKey;
  final IconData icon;

  /// Before 12:00, before 17:00, later.
  static _Period of(final String hhmm) {
    final int hour = int.tryParse(hhmm.split(':').first) ?? 0;
    return hour < 12
        ? morning
        : hour < 17
        ? afternoon
        : evening;
  }
}

class _QuickServiceFormScreenState extends State<QuickServiceFormScreen> {
  final QuickServiceRepository _repo = QuickServiceRepository();
  final TextEditingController _notes = TextEditingController();

  late int _cleaners = 1;
  late int _hours = widget.config.minHours;
  bool _withMaterials = false;
  /// Ladies Cleaning has no Now / Schedule: the customer always picks a day and a start time.
  static const bool _now = false;
  int _dayIndex = 0;
  String? _time;

  /// First of the four day chips; moves when a later date is picked.
  int _firstDay = 0;
  _Period? _period;

  /// Free start times of the day for the chosen cleaners, hours and materials.
  List<String> _slots = [];
  bool _loadingSlots = true;
  int _slotsRequest = 0;
  Timer? _slotsDelay;

  /// Price from the server (VAT and fees) and the choices it belongs to.
  QuickServiceQuote? _loadedQuote;
  String? _quoteFor;
  bool _loadingQuote = false;
  bool _billExpanded = true;

  List<GetAddressModel> _addresses = [];
  GetAddressModel? _address;
  bool _loadingAddresses = true;
  bool _opening = false;

  QuickServiceConfig get c => widget.config;

  DateTime _dayAt(final int index) =>
      DateTime(c.today.year, c.today.month, c.today.day + index);

  DateTime get _day => _dayAt(_dayIndex);

  String get _date =>
      '${_day.year.toString().padLeft(4, '0')}-${_day.month.toString().padLeft(2, '0')}-${_day.day.toString().padLeft(2, '0')}';

  static int _minutes(final String hhmm) {
    final List<String> p = hhmm.split(':');
    return (int.tryParse(p[0]) ?? 0) * 60 +
        (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  static String _hhmm(final int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  /// Start times of the chosen day that leave room for the whole booking. Only
  /// used when the server's free times cannot be loaded; it checks again when
  /// the request is sent.
  List<String> get _bookableTimes {
    final int start = _minutes(c.dayStart);
    final int lastStart = min(_minutes(c.dayEnd), 24 * 60) - _hours * 60;
    final int earliest = _dayIndex == 0 ? _minutes(c.nowTime) + c.minLeadMinutes : 0;
    return [
      for (int m = start; m <= lastStart; m += 30)
        if (m >= earliest) _hhmm(m),
    ];
  }

  /// "Now" ends before midnight too.
  bool get _nowFits => _minutes(c.nowTime) + 5 + _hours * 60 <= 24 * 60;

  double get _subtotal => c.rate(_withMaterials) * _cleaners * _hours;

  bool get _guest => !HiveRepository.isUserLoggedIn;
  late bool _wasGuest = _guest;

  /// The guest logged in from the login sheet: load the saved addresses now.
  void _reloadAfterLogin() {
    if (_wasGuest && !_guest) {
      _wasGuest = false;
      WidgetsBinding.instance.addPostFrameCallback((final _) {
        if (mounted) _loadAddresses();
      });
    }
  }

  bool get _ready =>
      (_guest || _address != null) && (_now ? _nowFits : !_loadingSlots && _slots.contains(_time));

  /// The chosen part of the day, or the first one with a free time.
  _Period? get _shownPeriod {
    final Set<_Period> free = _slots.map(_Period.of).toSet();
    if (free.contains(_period)) return _period;
    return _Period.values.where(free.contains).firstOrNull;
  }

  /// "9:00 AM – 11:00 AM"
  String _timeRange(final String start) =>
      '${qsTime(context, start)} – ${qsTime(context, _hhmm(_minutes(start) + _hours * 60))}';

  /// Changes a choice the free times depend on and loads them again.
  void _change(final VoidCallback update) {
    setState(update);
    _loadSlots();
  }

  /// Loads the free times. Waits a moment first, so tapping + three times
  /// sends one request; only the answer to the latest choice counts.
  void _loadSlots() {
    final int request = ++_slotsRequest;
    _slotsDelay?.cancel();
    setState(() => _loadingSlots = true);
    _slotsDelay = Timer(const Duration(milliseconds: 300), () async {
      List<String> slots;
      try {
        slots = await _repo.slots(
          date: _date,
          cleaners: _cleaners,
          hours: _hours,
          withMaterials: _withMaterials,
          addressId: _address?.id,
          latitude: HiveRepository.getLatitude,
          longitude: HiveRepository.getLongitude,
        );
      } catch (_) {
        slots = _bookableTimes;
      }
      if (!mounted || request != _slotsRequest) return;
      setState(() {
        _slots = slots;
        _loadingSlots = false;
        if (!slots.contains(_time)) _time = null;
      });
      _loadQuote();
    });
  }

  String get _priceKey =>
      '${_address?.id}|$_cleaners|$_hours|$_withMaterials';

  /// The server's price, or null while it is not known for these choices.
  QuickServiceQuote? get _quote =>
      _quoteFor == _priceKey ? _loadedQuote : null;

  /// The price needs an address. It is the same at any time of the day, so
  /// before the customer picks one, any bookable time is sent.
  Future<void> _loadQuote() async {
    final String? time =
        _time ?? _slots.firstOrNull ?? _bookableTimes.firstOrNull;
    if (_address == null || _quote != null || time == null) return;
    final String key = _priceKey;
    setState(() => _loadingQuote = true);
    QuickServiceQuote? quote;
    try {
      quote = await _repo.quote(
        addressId: _address!.id ?? '',
        cleaners: _cleaners,
        hours: _hours,
        withMaterials: _withMaterials,
        now: _now,
        date: _date,
        time: time,
      );
    } catch (_) {
      // Only the subtotal is shown; the review loads the price again.
    }
    if (!mounted || key != _priceKey) return;
    setState(() {
      _loadingQuote = false;
      if (quote != null) {
        _loadedQuote = quote;
        _quoteFor = key;
      }
    });
  }

  void _setDay(final int index) => _change(() => _dayIndex = index);

  Future<void> _pickDate() async {
    final DateTime? picked = await QsCalendarSheet.show(
      context,
      first: _dayAt(0),
      last: _dayAt(c.daysAhead),
      selected: _day,
    );
    if (!mounted || picked == null) return;
    int index = 0;
    while (index < c.daysAhead && _dayAt(index).isBefore(picked)) {
      index++;
    }
    if (index < _firstDay || index > _firstDay + 3) {
      _firstDay = min(index, max(0, c.daysAhead - 3));
    }
    _setDay(index);
  }

  /// Guests can fill the form; they log in before choosing an address or sending.
  bool _askLogin() {
    if (!_guest) return false;
    UiUtils.showBottomSheet(
      context: context,
      enableDrag: true,
      isScrollControlled: true,
      useSafeArea: true,
      child: const LoginRequiredBottomSheet(),
    );
    return true;
  }

  @override
  void initState() {
    super.initState();
    // Today has no start time left (late, or inside the lead time): open on the first day that has one.
    while (_bookableTimes.isEmpty && _dayIndex < c.daysAhead) {
      _dayIndex++;
    }
    _loadAddresses();
  }

  @override
  void dispose() {
    _slotsDelay?.cancel();
    _notes.dispose();
    super.dispose();
  }

  /// The free times follow the address, so they load after it.
  Future<void> _loadAddresses() async {
    await _fetchAddresses();
    if (mounted) _loadSlots();
  }

  Future<void> _fetchAddresses() async {
    if (_guest) {
      setState(() => _loadingAddresses = false);
      return;
    }
    setState(() => _loadingAddresses = true);
    try {
      final List<GetAddressModel> list = await AddressRepository()
          .fetchAddress();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _address = list.firstWhere(
          (final a) => a.id == _address?.id,
          orElse: () => list.firstWhere(
            (final a) => a.isDefault == '1',
            orElse: () => list.isNotEmpty ? list.first : GetAddressModel(),
          ),
        );
        if (_address?.id == null) _address = null;
        _loadingAddresses = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAddresses = false);
    }
  }

  void _setHours(final int h) => _change(() => _hours = h);

  Future<void> _pickAddress() async {
    if (_askLogin()) return;
    final GetAddressModel? picked = await showModalBottomSheet<GetAddressModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (final sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            children: [
              QsSectionTitle(qsText(context, 'qsChooseAddress')),
              for (final a in _addresses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => Navigator.pop(sheet, a),
                    borderRadius: BorderRadius.circular(14),
                    child: QsCard(
                      padding: const EdgeInsets.all(12),
                      borderColor: a.id == _address?.id
                          ? context.colors.backgroundBrand
                          : null,
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            color: context.colors.backgroundBrand,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CustomText(
                                  (a.type ?? '').capitalize(),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                                CustomText(
                                  a.address ?? '',
                                  maxLines: 2,
                                  fontSize: 12,
                                  color: context.colors.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: () => Navigator.pop(sheet, GetAddressModel(id: _addNew)),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: Text(qsText(context, 'qsAddAddress')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    if (picked.id == _addNew) {
      await _addAddress();
    } else {
      _change(() => _address = picked);
    }
  }

  static const String _addNew = '__add__';

  Future<void> _addAddress() async {
    if (_askLogin()) return;
    await Navigator.pushNamed(
      context,
      manageAddressScreen,
      arguments: {'appBarTitle': 'address'},
    );
    if (mounted) await _loadAddresses();
  }

  Future<void> _continue() async {
    if (!_ready || _opening) return;
    if (_askLogin()) return;
    setState(() => _opening = true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.backgroundSecondary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (final _) => _ReviewSheet(
        config: c,
        address: _address!,
        cleaners: _cleaners,
        hours: _hours,
        withMaterials: _withMaterials,
        now: _now,
        date: _date,
        time: _time ?? '',
        timeRange: _time == null ? '' : _timeRange(_time!),
        dayLabel: _dayLabel(_dayIndex),
        notes: _notes.text.trim(),
        repo: _repo,
        onChangeTime: () {
          _change(() => _time = null);
        },
      ),
    );
    if (mounted) setState(() => _opening = false);
  }

  String _dayLabel(final int index) {
    if (index == 0) return qsText(context, 'qsToday');
    if (index == 1) return qsText(context, 'qsTomorrow');
    final DateTime d = _dayAt(index);
    const List<String> en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const List<String> ar = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return (isArabicApp(context) ? ar : en)[d.weekday - 1];
  }

  @override
  Widget build(final BuildContext context) {
    _reloadAfterLogin();
    return _page(context);
  }

  Widget _page(final BuildContext context) => Scaffold(
    backgroundColor: context.colors.backgroundSecondary,
    appBar: AppBar(
      backgroundColor: context.colors.surfacePrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: context.colors.textPrimary),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(
            qsText(context, 'qsShortTitle'),
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: context.colors.textPrimary,
          ),
          CustomText(
            qsText(context, 'qsTitle'),
            fontSize: 12,
            color: context.colors.textSecondary,
          ),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      children: [
        _cleanersCard(),
        const SizedBox(height: 8),
        _hoursCard(),
        const SizedBox(height: 8),
        _materialsCard(),
        const SizedBox(height: 8),
        _whenCard(),
        const SizedBox(height: 8),
        _whereCard(),
        const SizedBox(height: 8),
        _notesCard(),
        const SizedBox(height: 8),
        _billCard(),
      ],
    ),
    bottomNavigationBar: _continueBar(),
  );

  static const EdgeInsets _cardPadding = EdgeInsets.all(10);

  /// Icon, title and an optional text at the end of a section's first line.
  Widget _sectionHeader(final IconData icon, final String title, {final Widget? trailing}) =>
      Row(
        children: [
          QsIconTile(icon),
          const SizedBox(width: 10),
          Expanded(
            child: CustomText(title, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (trailing != null) trailing,
        ],
      );

  Widget _cleanersCard() => QsCard(
    padding: _cardPadding,
    child: Row(
      children: [
        const QsIconTile(Icons.groups_rounded),
        const SizedBox(width: 10),
        Expanded(
          child: CustomText(
            qsText(context, 'qsHowMany'),
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _stepButton(Icons.remove_rounded, _cleaners > 1, () => _change(() => _cleaners--)),
        SizedBox(
          width: 40,
          child: Center(
            child: CustomText(
              '$_cleaners',
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _stepButton(Icons.add_rounded, _cleaners < c.maxCleaners, () => _change(() => _cleaners++), filled: true),
      ],
    ),
  );

  Widget _stepButton(final IconData icon, final bool enabled, final VoidCallback onTap, {final bool filled = false}) =>
      InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: !enabled
                ? context.colors.backgroundTertiary
                : filled
                ? context.colors.backgroundBrand
                : context.colors.backgroundBrandSubtle,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: !enabled
                ? context.colors.textDisabled
                : filled
                ? Colors.white
                : context.colors.backgroundBrand,
          ),
        ),
      );

  Widget _hoursCard() {
    final List<int> hours = [for (int h = c.minHours; h <= c.maxHours; h++) h];
    return QsCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            Icons.schedule_rounded,
            qsText(context, 'qsHowLong'),
            trailing: CustomText(
              qsFormat(context, 'qsMinHours', {'n': c.minHours}),
              fontSize: 12,
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          // Always one row: the chips share the width, and only scroll
          // sideways if the admin allows too many hours to fit.
          LayoutBuilder(
            builder: (final context, final box) {
              const double gap = 6;
              final double w = max(
                32,
                (box.maxWidth - gap * (hours.length - 1)) / max(1, hours.length),
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (int i, int h) in hours.indexed) ...[
                      if (i > 0) const SizedBox(width: gap),
                      SizedBox(
                        width: w,
                        child: QsChip(
                          label: '$h',
                          subLabel: qsText(context, 'qsHoursShort'),
                          selected: h == _hours,
                          onTap: () => _setHours(h),
                          compact: true,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Two choice cards of the same size next to each other.
  Widget _optionPair(final Widget first, final Widget second) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first),
        const SizedBox(width: 8),
        Expanded(child: second),
      ],
    ),
  );

  Widget _materialsCard() => QsCard(
    padding: _cardPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CustomText(
              qsText(context, 'qsMaterials'),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            const SizedBox(width: 6),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => showQsMaterialsSheet(context),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.info_rounded,
                  size: 19,
                  color: context.colors.backgroundBrand,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _optionPair(
          QsOptionCard(
            icon: Icons.cleaning_services_outlined,
            title: qsText(context, 'qsWithout'),
            subtitle: qsText(context, 'qsWithoutHint'),
            selected: !_withMaterials,
            onTap: () => _change(() => _withMaterials = false),
          ),
          QsOptionCard(
            icon: Icons.inventory_2_outlined,
            title: qsText(context, 'qsWith'),
            subtitle: qsText(context, 'qsWithHint'),
            selected: _withMaterials,
            onTap: () => _change(() => _withMaterials = true),
          ),
        ),
      ],
    ),
  );

  Widget _whenCard() => QsCard(
    padding: _cardPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          qsText(context, 'qsWhen'),
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        const SizedBox(height: 6),
        _dateBox(),
        const SizedBox(height: 8),
        _chipRow(4, [
          for (int i = _firstDay; i <= min(_firstDay + 3, c.daysAhead); i++)
            QsChip(
              key: ValueKey('qsDay$i'),
              label: _dayLabel(i),
              subLabel: '${_dayAt(i).day}/${_dayAt(i).month}',
              selected: i == _dayIndex,
              compact: true,
              onTap: () => _setDay(i),
            ),
        ]),
        const SizedBox(height: 10),
        CustomText(
          qsText(context, 'qsPickTime'),
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.colors.textSecondary,
        ),
        const SizedBox(height: 6),
        if (_loadingSlots)
          const SizedBox(
            height: 110,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (_slots.isEmpty)
          CustomText(
            qsText(context, 'qsNoFreeTimes'),
            fontSize: 12,
            color: context.colors.textError,
          )
        else ...[
          _chipRow(3, [
            for (final p in _Period.values)
              QsChip(
                key: ValueKey(p),
                icon: p.icon,
                label: qsText(context, p.textKey),
                selected: p == _shownPeriod,
                enabled: _slots.any((final t) => _Period.of(t) == p),
                compact: true,
                onTap: () => setState(() => _period = p),
              ),
          ]),
          const SizedBox(height: 8),
          _chipRow(4, [
            for (final t in _slots)
              if (_Period.of(t) == _shownPeriod) _timeChip(t),
          ]),
        ],
        if (!_loadingSlots && _time != null) ...[
          const SizedBox(height: 8),
          _serviceTime(_time!),
        ],
      ],
    ),
  );

  /// Chips of the same width, [perRow] in a row.
  Widget _chipRow(final int perRow, final List<Widget> chips) => LayoutBuilder(
    builder: (final _, final box) {
      const double gap = 6;
      final double w = (box.maxWidth - gap * (perRow - 1)) / perRow - 0.01;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final chip in chips) SizedBox(width: w, child: chip)],
      );
    },
  );

  Widget _timeChip(final String t) {
    final (String time, String half) = qsTimeParts(context, t);
    return QsChip(
      key: ValueKey('qsTime$t'),
      label: time,
      subLabel: half,
      selected: t == _time,
      compact: true,
      onTap: () {
        setState(() => _time = t);
        _loadQuote();
      },
    );
  }

  /// The chosen date; opens the calendar.
  Widget _dateBox() => InkWell(
    onTap: _pickDate,
    borderRadius: BorderRadius.circular(12),
    child: _softBox(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 18,
            color: context.colors.backgroundBrand,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomText(
              '${_dayLabel(_dayIndex)}, ${_day.day}/${_day.month}/${_day.year}',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: context.colors.textSecondary,
          ),
        ],
      ),
    ),
  );

  /// Start and end of the service for the chosen time and hours.
  Widget _serviceTime(final String start) => _softBox(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Row(
      children: [
        Icon(
          Icons.schedule_rounded,
          size: 18,
          color: context.colors.backgroundBrand,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(
                qsText(context, 'qsServiceTime'),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              CustomText(
                qsFormat(context, 'qsHoursOfCleaning', {'n': _hours}),
                fontSize: 11.5,
                color: context.colors.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CustomText(
          _timeRange(start),
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ],
    ),
  );

  /// Section with its icon at the side and the title above [children].
  Widget _sideIconCard(final IconData icon, final String title, final List<Widget> children) => QsCard(
    padding: _cardPadding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        QsIconTile(icon),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(title, fontSize: 15, fontWeight: FontWeight.w700),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      ],
    ),
  );

  /// Soft box inside the address and notes sections.
  Widget _softBox({required final Widget child, required final EdgeInsets padding}) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.backgroundSecondary,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );

  Widget _whereCard() => _sideIconCard(
    Icons.location_on_rounded,
    qsText(context, 'qsWhere'),
    [
      if (_loadingAddresses)
        const Center(child: CircularProgressIndicator(strokeWidth: 2))
      else if (_address == null)
        InkWell(
          onTap: _addAddress,
          child: _softBox(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Icon(Icons.add_location_alt_outlined, color: context.colors.backgroundBrand),
                const SizedBox(width: 10),
                Expanded(
                  child: CustomText(
                    qsText(context, 'qsAddAddress'),
                    fontWeight: FontWeight.w700,
                    color: context.colors.textBrand,
                  ),
                ),
              ],
            ),
          ),
        )
      else
        InkWell(
          onTap: _pickAddress,
          borderRadius: BorderRadius.circular(12),
          child: _softBox(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(
                        (_address!.type ?? '').capitalize(),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      CustomText(
                        _address!.address ?? '',
                        maxLines: 2,
                        fontSize: 12.5,
                        color: context.colors.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                CustomText(
                  qsText(context, 'qsChange'),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.colors.textBrand,
                ),
              ],
            ),
          ),
        ),
      if (!_loadingAddresses && _address != null && _addresses.length < 2) ...[
        const SizedBox(height: 6),
        GestureDetector(
          onTap: _addAddress,
          child: CustomText(
            '+ ${qsText(context, 'qsAddAddress')}',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: context.colors.textBrand,
          ),
        ),
      ],
    ],
  );

  Widget _notesCard() => _sideIconCard(
    Icons.edit_note_rounded,
    qsText(context, 'qsNotes'),
    [
      _softBox(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
        child: TextField(
          controller: _notes,
          minLines: 1,
          maxLines: 3,
          maxLength: 300,
          decoration: InputDecoration(
            hintText: qsText(context, 'qsNotesHint'),
            hintStyle: TextStyle(color: context.colors.textTertiary, fontSize: 13),
            isDense: true,
            filled: false,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    ],
  );

  /// The same bill card as the checkout of the other services.
  Widget _billCard() {
    final QuickServiceQuote? q = _quote;
    final bool loading =
        q == null && _address != null && (_loadingSlots || _loadingQuote);
    final String total = c.money(q?.total ?? _subtotal);
    Widget row(final String title, final double amount) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ChargesTile(title: title, value: '+ ${c.money(amount)}', fontSize: 14),
    );
    return CheckoutBillDetailsCard(
      margin: EdgeInsets.zero,
      isExpanded: _billExpanded,
      onToggle: () => setState(() => _billExpanded = !_billExpanded),
      showSavedBanner: false,
      savedAmountText: '',
      finalTotalText: total,
      rows: [
        ChargesTile(
          title: 'subTotal'.translate(context: context),
          value: c.money(q?.subtotal ?? _subtotal),
          fontSize: 14,
        ),
        if (q != null && q.taxAmount > 0)
          row(
            '${qsText(context, 'qsVat')}${q.taxPercentage > 0 ? ' (${q.taxPercentage.toStringAsFixed(q.taxPercentage % 1 == 0 ? 0 : 1)}%)' : ''}',
            q.taxAmount,
          ),
        if (q != null)
          for (final fee in q.fees)
            row(fee.key.isEmpty ? qsText(context, 'qsFees') : fee.key, fee.value),
        const SizedBox(height: 8),
        Divider(height: 1, color: context.colors.borderDefault),
        const SizedBox(height: 8),
        if (loading)
          const LinearProgressIndicator(minHeight: 2)
        else ...[
          ChargesTile(
            title: q == null
                ? qsText(context, 'qsTotalExclVat')
                : qsText(context, 'qsTotal'),
            value: total,
            fontSize: 16,
            fontweight: FontWeight.w700,
            titleColor: context.colors.textPrimary,
            valueColor: context.colors.textBrand,
          ),
          if (q == null) ...[
            const SizedBox(height: 4),
            CustomText(
              qsText(context, 'qsPriceNote'),
              fontSize: 12,
              color: context.colors.textSecondary,
            ),
          ],
        ],
      ],
    );
  }

  /// Full-width button, like the checkout; with the total once the server gave it.
  Widget _continueBar() => Container(
    padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
    decoration: BoxDecoration(
      color: context.colors.surfacePrimary,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, -4),
        ),
      ],
    ),
    child: QsPrimaryButton(
      label: _quote == null
          ? qsText(context, 'qsContinue')
          : '${qsText(context, 'qsContinue')} · ${c.money(_quote!.total)}',
      loading: _opening,
      onTap: _ready ? _continue : null,
    ),
  );
}

/// Review: what was chosen, the price with VAT from the server, and payment.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({
    required this.config,
    required this.address,
    required this.cleaners,
    required this.hours,
    required this.withMaterials,
    required this.now,
    required this.date,
    required this.time,
    required this.timeRange,
    required this.dayLabel,
    required this.notes,
    required this.repo,
    required this.onChangeTime,
  });

  final QuickServiceConfig config;
  final GetAddressModel address;
  final int cleaners;
  final int hours;
  final bool withMaterials;
  final bool now;
  final String date;
  final String time;

  /// Start and end, as shown to the customer.
  final String timeRange;
  final String dayLabel;
  final String notes;
  final QuickServiceRepository repo;
  final VoidCallback onChangeTime;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  QuickServiceQuote? _quote;
  String? _error;
  bool _sending = false;
  late final List<Map<String, dynamic>> _methods = QuickServicePayment.methods(context);
  String? _method;

  QuickServiceConfig get c => widget.config;

  @override
  void initState() {
    super.initState();
    _loadQuote();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _method ??= _methods.isNotEmpty ? _methods.first['paymentType'] as String : null;
  }

  Future<void> _loadQuote() async {
    setState(() => _error = null);
    try {
      final QuickServiceQuote q = await widget.repo.quote(
        addressId: widget.address.id ?? '',
        cleaners: widget.cleaners,
        hours: widget.hours,
        withMaterials: widget.withMaterials,
        now: widget.now,
        date: widget.date,
        time: widget.time,
      );
      if (mounted) setState(() => _quote = q);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _send() async {
    if (_method == null || _quote == null || _sending) return;
    setState(() => _sending = true);
    try {
      final QuickServiceRequest request = await widget.repo.send(
        addressId: widget.address.id ?? '',
        cleaners: widget.cleaners,
        hours: widget.hours,
        withMaterials: widget.withMaterials,
        now: widget.now,
        date: widget.date,
        time: widget.time,
        notes: widget.notes,
        paymentMethod: AfsMethod.apiName(_method!),
      );
      if (!mounted) return;
      if (request.status == 'no_match') {
        Navigator.pop(context);
        await Navigator.push(
          context,
          QuickServiceStatusScreen.route('', initial: request, onChangeTime: widget.onChangeTime),
        );
        return;
      }
      QuickServicePayment.remember(request.id, _method!);
      // The form is done: the status screen replaces it.
      final NavigatorState nav = Navigator.of(context);
      nav.pop();
      await nav.pushReplacement(
        QuickServiceStatusScreen.route(request.id, initial: request),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      UiUtils.showMessage(context, e.toString(), ToastificationType.error);
    }
  }

  @override
  Widget build(final BuildContext context) {
    final QuickServiceQuote? q = _quote;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.borderStrong,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                CustomText(
                  qsText(context, 'qsReview'),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
                const SizedBox(height: 14),
                QsCard(
                  child: Column(
                    children: [
                      _line(Icons.cleaning_services_rounded, qsText(context, 'qsService'),
                          '${qsText(context, 'qsTitle')}\n${qsFormat(context, 'qsSummaryLine', {
                            'c': widget.cleaners,
                            'cleaners': qsText(context, widget.cleaners == 1 ? 'qsCleaner' : 'qsCleaners'),
                            'h': widget.hours,
                            'm': qsText(context, widget.withMaterials ? 'qsWithMaterialsShort' : 'qsWithoutMaterialsShort'),
                          })}'),
                      const Divider(height: 22),
                      _line(Icons.schedule_rounded, qsText(context, 'qsDateTime'),
                          widget.now ? qsText(context, 'qsAsap') : '${widget.dayLabel}, ${widget.date}\n${widget.timeRange}'),
                      const Divider(height: 22),
                      _line(Icons.location_on_outlined, qsText(context, 'qsAddress'), widget.address.address ?? ''),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                QsCard(
                  child: q == null
                      ? (_error != null
                          ? Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: context.colors.textError.withValues(alpha: 0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(Icons.location_off_outlined, color: context.colors.textError, size: 22),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          _error!,
                                          style: TextStyle(
                                            fontSize: 14,
                                            height: 1.35,
                                            fontWeight: FontWeight.w600,
                                            color: context.colors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _loadQuote,
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: Text(qsText(context, 'qsTryAgain')),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: context.colors.backgroundBrand,
                                      side: BorderSide(color: context.colors.backgroundBrand.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            ))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            QsSectionTitle(qsText(context, 'qsPriceDetails')),
                            QsPriceRow(
                              qsFormat(context, 'qsSubtotalLine', {
                                'c': widget.cleaners,
                                'h': widget.hours,
                                'r': c.money(q.rate),
                              }),
                              c.money(q.subtotal),
                            ),
                            if (q.taxAmount > 0)
                              QsPriceRow(
                                '${qsText(context, 'qsVat')}${q.taxPercentage > 0 ? ' (${q.taxPercentage.toStringAsFixed(q.taxPercentage % 1 == 0 ? 0 : 1)}%)' : ''}',
                                c.money(q.taxAmount),
                              ),
                            for (final fee in q.fees)
                              QsPriceRow(fee.key.isEmpty ? qsText(context, 'qsFees') : fee.key, c.money(fee.value)),
                            const Divider(height: 18),
                            QsPriceRow(qsText(context, 'qsTotal'), c.money(q.total), bold: true),
                          ],
                        ),
                ),
                const SizedBox(height: 14),
                PaymentMethodSelector(
                  methods: _methods,
                  selectedMethod: _method,
                  title: qsText(context, 'qsPayment'),
                  onSelected: (final m) => setState(() => _method = m),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.verified_user_outlined, size: 18, color: context.colors.textSuccess),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomText(
                        qsText(context, 'qsPayAfterAccept'),
                        fontSize: 12.5,
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12 + MediaQuery.paddingOf(context).bottom),
            child: QsPrimaryButton(
              label: q == null
                  ? qsText(context, 'qsConfirmRequest')
                  : '${qsText(context, 'qsConfirmRequest')} · ${c.money(q.total)}',
              loading: _sending,
              onTap: q != null && _method != null ? _send : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(final IconData icon, final String label, final String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: context.colors.backgroundBrand),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomText(label, fontSize: 12, color: context.colors.textSecondary),
            const SizedBox(height: 2),
            CustomText(value, fontSize: 13.5, fontWeight: FontWeight.w600, maxLines: 3),
          ],
        ),
      ),
    ],
  );
}
