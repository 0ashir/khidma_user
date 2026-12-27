import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';
import 'package:e_demand/data/repository/quickServiceRepository.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'quickServicePayment.dart';
import 'quickServiceTexts.dart';
import 'quickServiceWidgets.dart';

/// Pushes of type `quick_service_update` bump this so an open status screen
/// refreshes at once instead of at its next poll.
class QuickServiceEvents {
  static final ValueNotifier<int> updates = ValueNotifier<int>(0);

  static void notify() => updates.value++;
}

/// Live state of one request: searching (radar + countdown), confirmed
/// (company + payment), no cleaners, or cancelled.
class QuickServiceStatusScreen extends StatefulWidget {
  const QuickServiceStatusScreen({
    required this.requestId,
    this.initial,
    this.onChangeTime,
    super.key,
  });

  final String requestId;
  final QuickServiceRequest? initial;

  /// Back to the form with "Schedule" selected (no cleaners screen).
  final VoidCallback? onChangeTime;

  static Route route(
    final String requestId, {
    final QuickServiceRequest? initial,
    final VoidCallback? onChangeTime,
  }) => CupertinoPageRoute(
    builder: (final _) => QuickServiceStatusScreen(
      requestId: requestId,
      initial: initial,
      onChangeTime: onChangeTime,
    ),
  );

  @override
  State<QuickServiceStatusScreen> createState() =>
      _QuickServiceStatusScreenState();
}

class _QuickServiceStatusScreenState extends State<QuickServiceStatusScreen>
    with SingleTickerProviderStateMixin {
  final QuickServiceRepository _repo = QuickServiceRepository();
  late final AnimationController _radar;

  QuickServiceRequest? _request;
  Timer? _poll;
  Timer? _tick;
  int _secondsLeft = 0;
  bool _cancelling = false;
  bool _paying = false;
  bool _autoPayTried = false;

  @override
  void initState() {
    super.initState();
    _radar = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _apply(widget.initial);
    if (widget.requestId.isNotEmpty) {
      _refresh();
      _poll = Timer.periodic(const Duration(seconds: 3), (final _) {
        if (_request == null || _request!.isSearching || _request!.needsPayment) {
          _refresh();
        }
      });
      QuickServiceEvents.updates.addListener(_refresh);
    }
    _tick = Timer.periodic(const Duration(seconds: 1), (final _) {
      if (_secondsLeft > 0 && mounted) setState(() => _secondsLeft--);
    });
  }

  @override
  void dispose() {
    QuickServiceEvents.updates.removeListener(_refresh);
    _poll?.cancel();
    _tick?.cancel();
    _radar.dispose();
    super.dispose();
  }

  void _apply(final QuickServiceRequest? r) {
    if (r == null) return;
    final bool justAccepted = r.isAccepted && !(_request?.isAccepted ?? false);
    _request = r;
    _secondsLeft = r.secondsLeft;
    if (justAccepted && r.needsPayment && !_autoPayTried) {
      _autoPayTried = true;
      // Pay right away; the screen keeps a "Pay now" button for retries.
      WidgetsBinding.instance.addPostFrameCallback((final _) => _pay());
    }
  }

  Future<void> _refresh() async {
    if (widget.requestId.isEmpty) return;
    try {
      final QuickServiceRequest r = await _repo.status(widget.requestId);
      if (mounted) setState(() => _apply(r));
    } catch (_) {
      // The next poll tries again.
    }
  }

  Future<void> _cancel() async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (final d) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(qsText(context, 'qsCancelAsk')),
        content: Text(qsText(context, 'qsCancelAskBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(qsText(context, 'qsKeepWaiting')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(
              qsText(context, 'qsYesCancel'),
              style: TextStyle(color: context.colors.textError),
            ),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      final QuickServiceRequest? r = await _repo.cancel(widget.requestId);
      if (mounted) setState(() => _apply(r));
    } catch (e) {
      // A company may have accepted a moment earlier.
      if (mounted) {
        UiUtils.showMessage(context, e.toString(), ToastificationType.info);
      }
      await _refresh();
    }
    if (mounted) setState(() => _cancelling = false);
  }

  Future<void> _pay() async {
    final QuickServiceRequest? r = _request;
    if (r == null || r.orderId == null || _paying || !mounted) return;
    setState(() => _paying = true);
    final bool? paid = await QuickServicePayment.pay(
      context,
      orderId: r.orderId!,
      type: QuickServicePayment.choiceFor(r.id, r.paymentMethod),
      amount: r.money(r.total),
      payee: r.company?.name ?? '',
    );
    if (!mounted) return;
    setState(() => _paying = false);
    if (paid != false) await _refresh();
  }

  void _openBooking() {
    final String? orderId = _request?.orderId;
    if (orderId == null) return;
    Navigator.pushNamed(
      context,
      bookingDetails,
      arguments: {'bookingId': orderId},
    );
  }

  void _home() => Navigator.of(context).popUntil((final r) => r.isFirst);

  @override
  Widget build(final BuildContext context) {
    final QuickServiceRequest? r = _request;
    final Widget body;
    if (r == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (r.isSearching) {
      body = _searching(r);
    } else if (r.isAccepted) {
      body = _confirmed(r);
    } else if (r.status == 'cancelled') {
      body = _ended(
        icon: Icons.cancel_outlined,
        color: context.colors.textSecondary,
        title: qsText(context, 'qsCancelledTitle'),
        text: qsText(context, 'qsCancelledBody'),
        actions: [
          QsPrimaryButton(label: qsText(context, 'qsBackHome'), onTap: _home),
        ],
      );
    } else {
      body = _ended(
        icon: Icons.search_off_rounded,
        color: context.colors.textWarning,
        title: qsText(context, 'qsNoMatchTitle'),
        text: (r.message ?? '').isNotEmpty
            ? r.message!
            : qsText(context, 'qsNoMatchBody'),
        actions: [
          QsPrimaryButton(
            label: qsText(context, 'qsTryAgain'),
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(height: 10),
          QsPrimaryButton(
            label: qsText(context, 'qsChangeTime'),
            outlined: true,
            onTap: () {
              widget.onChangeTime?.call();
              Navigator.pop(context);
            },
          ),
        ],
      );
    }
    return PopScope(
      // While searching the request lives on; leaving is fine, it can be
      // reopened from the Quick Service card.
      child: Scaffold(
        backgroundColor: context.colors.backgroundSecondary,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: context.colors.textPrimary),
          title: CustomText(
            qsText(context, 'qsShortTitle'),
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        body: SafeArea(child: body),
      ),
    );
  }

  Widget _searching(final QuickServiceRequest r) {
    final int m = _secondsLeft ~/ 60;
    final int s = _secondsLeft % 60;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        children: [
          const Spacer(),
          SizedBox(
            width: 230,
            height: 230,
            child: AnimatedBuilder(
              animation: _radar,
              builder: (final _, final _) => CustomPaint(
                painter: _RadarPainter(
                  progress: _radar.value,
                  color: context.colors.backgroundBrand,
                ),
                child: Center(
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: context.colors.backgroundBrand,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: context.colors.backgroundBrand.withValues(alpha: 0.35),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.cleaning_services_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          CustomText(
            qsText(context, 'qsSearchingTitle'),
            fontSize: 21,
            fontWeight: FontWeight.w800,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          CustomText(
            qsText(context, 'qsSearchingBody'),
            fontSize: 14,
            textAlign: TextAlign.center,
            color: context.colors.textSecondary,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: context.colors.surfacePrimary,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: context.colors.borderMuted),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 18, color: context.colors.textBrand),
                const SizedBox(width: 8),
                CustomText(
                  '${qsText(context, 'qsTimeLeft')}  ',
                  fontSize: 13,
                  color: context.colors.textSecondary,
                ),
                CustomText(
                  '$m:${s.toString().padLeft(2, '0')}',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ],
            ),
          ),
          const Spacer(),
          QsCard(child: _summary(r)),
          const SizedBox(height: 14),
          QsPrimaryButton(
            label: qsText(context, 'qsCancelRequest'),
            outlined: true,
            color: context.colors.textError,
            loading: _cancelling,
            onTap: _cancel,
          ),
        ],
      ),
    );
  }

  Widget _summary(final QuickServiceRequest r) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: qsPink.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.bolt_rounded, color: qsPink),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomText(
              qsFormat(context, 'qsSummaryLine', {
                'c': r.cleaners,
                'cleaners': qsText(context, r.cleaners == 1 ? 'qsCleaner' : 'qsCleaners'),
                'h': r.hours,
                'm': qsText(context, r.withMaterials ? 'qsWithMaterialsShort' : 'qsWithoutMaterialsShort'),
              }),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
            const SizedBox(height: 2),
            CustomText(
              r.bookingType == 'now'
                  ? qsText(context, 'qsAsap')
                  : '${r.date} · ${qsTime(context, r.time)}',
              fontSize: 12,
              color: context.colors.textSecondary,
            ),
          ],
        ),
      ),
      CustomText(r.money(r.total), fontSize: 15, fontWeight: FontWeight.w800),
    ],
  );

  Widget _confirmed(final QuickServiceRequest r) {
    final QuickServiceCompany? co = r.company;
    final bool paid = r.paymentStatus == 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: context.colors.backgroundSuccessSubtle,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_rounded,
              color: context.colors.textSuccess,
              size: 60,
            ),
          ),
        ),
        const SizedBox(height: 18),
        CustomText(
          qsText(context, 'qsConfirmedTitle'),
          fontSize: 22,
          fontWeight: FontWeight.w800,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        CustomText(
          qsFormat(context, 'qsConfirmedBody', {'company': co?.name ?? ''}),
          fontSize: 14,
          textAlign: TextAlign.center,
          color: context.colors.textSecondary,
        ),
        if (r.orderId != null) ...[
          const SizedBox(height: 4),
          CustomText(
            qsFormat(context, 'qsBookingNo', {'id': r.orderId!}),
            fontSize: 13,
            fontWeight: FontWeight.w600,
            textAlign: TextAlign.center,
            color: context.colors.textBrand,
          ),
        ],
        const SizedBox(height: 22),
        if (co != null)
          QsCard(
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: co.image.isEmpty
                        ? ColoredBox(
                            color: context.colors.backgroundBrandSubtle,
                            child: Icon(Icons.business_rounded, color: context.colors.backgroundBrand),
                          )
                        : CustomCachedNetworkImage(
                            networkImageUrl: co.image,
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(co.name, fontSize: 15, fontWeight: FontWeight.w800),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 17, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 3),
                          CustomText(
                            co.ratings > 0 ? '${co.rating.toStringAsFixed(1)} (${co.ratings})' : '—',
                            fontSize: 12.5,
                            color: context.colors.textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        QsCard(child: _summary(r)),
        const SizedBox(height: 12),
        QsCard(
          color: r.isCash
              ? null
              : (paid ? context.colors.backgroundSuccessSubtle : context.colors.backgroundWarningSubtle),
          child: Row(
            children: [
              Icon(
                r.isCash
                    ? Icons.payments_outlined
                    : (paid ? Icons.verified_rounded : Icons.credit_card_rounded),
                color: r.isCash
                    ? context.colors.textSecondary
                    : (paid ? context.colors.textSuccess : context.colors.textWarning),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CustomText(
                  r.isCash
                      ? qsText(context, 'qsPayCash')
                      : (paid ? qsText(context, 'qsPaid') : qsText(context, 'qsPayToConfirm')),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (r.needsPayment) ...[
          QsPrimaryButton(
            label: qsFormat(context, 'qsPayNow', {'amount': r.money(r.total)}),
            loading: _paying,
            onTap: _pay,
          ),
          const SizedBox(height: 10),
        ],
        QsPrimaryButton(
          label: qsText(context, 'qsViewBooking'),
          outlined: r.needsPayment,
          onTap: _openBooking,
        ),
      ],
    );
  }

  Widget _ended({
    required final IconData icon,
    required final Color color,
    required final String title,
    required final String text,
    required final List<Widget> actions,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      children: [
        const Spacer(),
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 56, color: color),
        ),
        const SizedBox(height: 22),
        CustomText(title, fontSize: 21, fontWeight: FontWeight.w800, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        CustomText(
          text,
          fontSize: 14,
          textAlign: TextAlign.center,
          color: context.colors.textSecondary,
        ),
        const Spacer(),
        ...actions,
      ],
    ),
  );
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(final Canvas canvas, final Size size) {
    final Offset center = size.center(Offset.zero);
    final double maxR = size.shortestSide / 2;
    for (int i = 0; i < 3; i++) {
      final double t = (progress + i / 3) % 1;
      canvas.drawCircle(
        center,
        maxR * (0.35 + 0.65 * t),
        Paint()
          ..color = color.withValues(alpha: (1 - t) * 0.22)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(final _RadarPainter old) => old.progress != progress;
}
