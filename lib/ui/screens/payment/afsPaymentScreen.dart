import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Full-screen part of an AFS payment: the bank's OTP page, the Apple Pay /
/// Google Pay button, and the card form where it cannot be shown inline.
/// Pops with an [AfsResult].
class AfsPaymentScreen extends StatefulWidget {
  const AfsPaymentScreen({
    required this.controller,
    required this.transactionId,
    this.amount = '',
    this.payee = '',
    super.key,
  });

  final AfsFormController controller;
  final String transactionId;

  /// Shown above the bank's page, so the customer knows what is confirmed.
  final String amount;
  final String payee;

  static Future<AfsResult> open(
    final BuildContext context, {
    required final AfsFormController controller,
    required final String transactionId,
    final String amount = '',
    final String payee = '',
  }) async {
    controller.lend(true);
    // The web view has to leave the checkout page before it can be shown here.
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return AfsResult.dismissed;
    final AfsResult? result = await Navigator.of(context).push<AfsResult>(
      CupertinoPageRoute(
        builder: (_) => AfsPaymentScreen(
          controller: controller,
          transactionId: transactionId,
          amount: amount,
          payee: payee,
        ),
      ),
    );
    return result ?? AfsResult.pending;
  }

  /// Google Pay with Google's own sheet. The bank's page is only shown when
  /// the bank wants the customer. Returns dismissed when the sheet was closed.
  static Future<AfsResult> payWithGooglePay(
    final BuildContext context, {
    required final AfsCheckout checkout,
    final String amount = '',
    final String payee = '',
  }) async {
    final String? token = await AfsGooglePay.openSheet(checkout);
    if (token == null) return AfsResult.dismissed;
    final AfsGooglePayAnswer answer = await AfsRepository().payWithGooglePay(
      transactionId: checkout.transactionId,
      token: token,
    );
    if (!context.mounted) return answer.result ?? AfsResult.pending;
    return _afterWallet(
      context,
      checkout,
      answer,
      amount: amount,
      payee: payee,
    );
  }

  /// Apple Pay with Apple's own sheet, no page in between. Only when
  /// [AfsApplePay.usable]; the sheet shows the server's answer before closing.
  static Future<AfsResult> payWithApplePay(
    final BuildContext context, {
    required final AfsCheckout checkout,
    final String amount = '',
    final String payee = '',
  }) async {
    final String? token = await AfsApplePay.openSheet(checkout, label: payee);
    if (token == null) return AfsResult.dismissed;
    final AfsGooglePayAnswer answer;
    try {
      answer = await AfsRepository().payWithApplePay(
        transactionId: checkout.transactionId,
        token: token,
      );
    } catch (_) {
      await AfsApplePay.finish(success: false);
      rethrow;
    }
    await AfsApplePay.finish(success: answer.result != AfsResult.failed);
    if (!context.mounted) return answer.result ?? AfsResult.pending;
    return _afterWallet(
      context,
      checkout,
      answer,
      amount: amount,
      payee: payee,
    );
  }

  /// The wallet's answer, or the bank's page when the bank wants the customer.
  static Future<AfsResult> _afterWallet(
    final BuildContext context,
    final AfsCheckout checkout,
    final AfsGooglePayAnswer answer, {
    final String amount = '',
    final String payee = '',
  }) async {
    if (answer.result != null) return answer.result!;
    if (!context.mounted) return AfsResult.pending;
    final AfsFormController form = AfsFormController()
      ..openBank(answer.bankUrl);
    try {
      return await open(
        context,
        controller: form,
        transactionId: checkout.transactionId,
        amount: amount,
        payee: payee,
      );
    } finally {
      form.dispose();
    }
  }

  @override
  State<AfsPaymentScreen> createState() => _AfsPaymentScreenState();
}

class _AfsPaymentScreenState extends State<AfsPaymentScreen> {
  /// Hides the page while the server is asked for the result.
  bool _covered = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    // The result may already be there while this page is still opening.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(widget.controller.result.then(_close)),
    );
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  Future<void> _askAndClose({final bool left = false}) async {
    if (_closing) return;
    if (mounted) setState(() => _covered = true);
    final AfsResult result = await AfsRepository().status(widget.transactionId);
    _close(left && result == AfsResult.failed ? AfsResult.dismissed : result);
  }

  Future<void> _onBack() async {
    if (_closing) return;
    final bool leave =
        await showDialog<bool>(
          context: context,
          builder: (final context) => AlertDialog(
            title: Text(afsText(context, 'leavePaymentTitle')),
            content: Text(afsText(context, 'leavePaymentMessage')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(afsText(context, 'stayHere')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(afsText(context, 'leave')),
              ),
            ],
          ),
        ) ??
        false;
    // Leaving does not stop a payment that was already sent.
    if (leave && mounted) await _askAndClose(left: true);
  }

  void _close(final AfsResult result) {
    if (_closing || !mounted) return;
    _closing = true;
    // The leave question may still be open above this page.
    Navigator.of(context).popUntil(
      (final route) => route == ModalRoute.of(context) || route.isFirst,
    );
    Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final AfsFormController form = widget.controller;
    final bool failed = form.status == AfsFormStatus.error;
    // The bank's own page, e.g. for its code; before that it is AFS's page.
    final bool bank = form.isPaying || form.isOutside;
    final bool busy =
        _covered || form.status == AfsFormStatus.loading || form.isBankLoading;
    // Bank pages can be tall: the keyboard gets the room of the extras.
    final bool typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (final didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: context.colors.backgroundSecondary,
        appBar: UiUtils.getSimpleAppBar(
          context: context,
          titleWidget: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bank) ...[
                Icon(
                  Icons.lock_rounded,
                  size: 18,
                  color: context.colors.textBrand,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: CustomText(
                  bank
                      ? afsText(context, 'verifyPaymentTitle')
                      : 'payment'.translate(context: context),
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  maxLines: 1,
                ),
              ),
            ],
          ),
          centerTitle: true,
          onLeadingTap: _onBack,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                if (bank && !typing) _buildSummary(context),
                Expanded(
                  // Keeps the web view when the parts around it come and go.
                  key: const ValueKey('page'),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    foregroundDecoration: BoxDecoration(
                      border: Border.all(color: context.colors.borderDefault),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: WebViewWidget(controller: form.web),
                        ),
                        if (busy || failed)
                          Positioned.fill(child: _buildCover(context, failed)),
                      ],
                    ),
                  ),
                ),
                if (bank && !typing)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      afsText(context, 'paymentByAfs'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(final BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: context.colors.surfacePrimary,
      border: Border.all(color: context.colors.borderDefault),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.amount.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.payee,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                widget.amount,
                style: TextStyle(
                  color: context.colors.textBrand,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        Text(
          afsText(context, 'bankConfirmNote'),
          style: TextStyle(color: context.colors.textSecondary, fontSize: 12),
        ),
      ],
    ),
  );

  Widget _buildCover(
    final BuildContext context,
    final bool failed,
  ) => ColoredBox(
    color: Colors.white,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!failed)
              CustomCircularProgressIndicator(color: context.colors.textBrand),
            const SizedBox(height: 16),
            Text(
              afsText(
                context,
                failed
                    ? 'cardFormFailed'
                    : _covered || widget.controller.isBankLoading
                    ? 'processingPayment'
                    : 'openingPayment',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF14213D), fontSize: 14),
            ),
            if (failed)
              TextButton(
                onPressed: _askAndClose,
                child: Text(afsText(context, 'goBack')),
              ),
          ],
        ),
      ),
    ),
  );
}
