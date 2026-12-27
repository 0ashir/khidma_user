import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Payment of a Quick Service booking. Nothing is charged while the request
/// is searching: the booking only exists once a company accepts, and the
/// customer pays it right after.
class QuickServicePayment {
  /// Cash, Stripe and AFS (card, Apple Pay, Google Pay); the other gateways
  /// need a redirect flow made for the cart checkout.
  static List<Map<String, dynamic>> methods(final BuildContext context) {
    final List<Map<String, dynamic>> all = context
        .read<SystemSettingCubit>()
        .getEnabledPaymentMethods(
          isPayLaterAllowed: true,
          isOnlinePaymentAllowed: true,
        );
    return all.where((final m) {
      final String type = m['paymentType']?.toString() ?? '';
      return type == 'cod' || type == 'stripe' || AfsMethod.isAfs(type);
    }).toList();
  }

  /// The wallet the customer picked; the server only knows "afs".
  static final Map<String, String> _choice = {};

  static void remember(final String requestId, final String type) =>
      _choice[requestId] = type;

  static String choiceFor(final String requestId, final String apiMethod) =>
      _choice[requestId] ?? apiMethod;

  /// True when the booking is paid, false when not, null when the bank is
  /// still deciding.
  static Future<bool?> pay(
    final BuildContext context, {
    required final String orderId,
    required final String type,
    required final String amount,
    required final String payee,
  }) async {
    if (type == 'stripe') {
      final settings = context
          .read<SystemSettingCubit>()
          .paymentGatewaysSettings;
      StripeService.init(
        settings?.stripePublishableKey,
        settings?.stripeMode,
      );
      final response = await StripeService.payWithPaymentSheet(
        orderId: orderId,
      );
      if (response.status == 'succeeded') return true;
      if (context.mounted &&
          response.status != 'cancelled' &&
          (response.message ?? '').isNotEmpty) {
        UiUtils.showMessage(
          context,
          response.message,
          ToastificationType.error,
        );
      }
      return false;
    }
    if (!AfsMethod.isAfs(type)) return false;

    final AfsFormController form = AfsFormController();
    AfsResult result = AfsResult.failed;
    String? problem;
    try {
      final AfsCheckout checkout = await AfsRepository().createCheckout(
        orderId: orderId,
      );
      if (!context.mounted) return false;
      if (checkout.alreadyPaid) {
        result = AfsResult.paid;
      } else if (type == AfsMethod.applePay && AfsApplePay.usable(checkout)) {
        result = await AfsPaymentScreen.payWithApplePay(
          context,
          checkout: checkout,
          amount: amount,
          payee: payee,
        );
      } else if (type == AfsMethod.googlePay && Platform.isAndroid) {
        result = await AfsPaymentScreen.payWithGooglePay(
          context,
          checkout: checkout,
          amount: amount,
          payee: payee,
        );
      } else {
        form.openCheckout(checkout, type, arabic: isArabicApp(context));
        result = await AfsPaymentScreen.open(
          context,
          controller: form,
          transactionId: checkout.transactionId,
          amount: amount,
          payee: payee,
        );
      }
    } catch (e) {
      problem = e.toString();
    }
    form.dispose();
    if (!context.mounted) return false;
    if (result == AfsResult.paid) return true;
    if (result == AfsResult.pending) {
      UiUtils.showMessage(
        context,
        afsText(context, 'paymentStillChecking'),
        ToastificationType.info,
      );
      return null;
    }
    UiUtils.showMessage(
      context,
      problem ??
          afsText(
            context,
            result == AfsResult.dismissed ? 'paymentLeft' : 'cardNotAccepted',
          ),
      result == AfsResult.dismissed
          ? ToastificationType.info
          : ToastificationType.error,
    );
    return false;
  }
}
