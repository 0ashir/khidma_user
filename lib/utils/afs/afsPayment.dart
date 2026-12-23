import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// AFS payments. The card number and CVV are typed into AFS's own page shown in
/// a web view, so card details never touch the app or the Khidma server.

/// What the customer sees as separate choices is one gateway for the API.
class AfsMethod {
  static const String card = 'afs';
  static const String applePay = 'afs_applepay';
  static const String googlePay = 'afs_googlepay';

  static bool isAfs(final String? type) => (type ?? '').startsWith('afs');

  /// `payment_method` sent to the API for a choice in the payment list.
  static String apiName(final String type) => isAfs(type) ? 'afs' : type;

  /// `method` of the AFS payment page.
  static String pageName(final String type) => switch (type) {
    applePay => 'applepay',
    googlePay => 'googlepay',
    _ => 'cards',
  };
}

/// The payment choice to mark: the customer's own choice while it is still
/// offered, otherwise the first one of the list.
String defaultPaymentMethod(
  final List<Map<String, dynamic>> methods, {
  required final String? current,
  required final bool chosen,
}) {
  if (methods.isEmpty) return 'cod';
  final bool offered = methods.any((final m) => m['paymentType'] == current);
  return chosen && offered ? current! : methods.first['paymentType'] as String;
}

/// Which wallets this phone can pay with.
class AfsWallets {
  static const MethodChannel _channel = MethodChannel('khidma/google_pay');
  static bool? _webView;
  static bool _googlePayTest = false;
  static bool _googlePayLive = false;

  /// Scripted pages may only use Apple Pay in a web view since iOS 16.
  static bool get applePayReady =>
      Platform.isIOS && iosMajorVersion(Platform.operatingSystemVersion) >= 16;

  /// Whether the web view can open Google Pay at all.
  static bool get googlePayInWebView => _webView ?? false;

  /// Whether the customer can pay with Google Pay on this phone. Google keeps
  /// its test and live wallets apart, so each has its own answer.
  /// The app shows Google's own sheet, so the web view does not matter.
  static bool googlePayReady({required final bool testMode}) =>
      testMode ? _googlePayTest : _googlePayLive;

  static int iosMajorVersion(final String version) =>
      int.tryParse(RegExp(r'(\d+)').firstMatch(version)?.group(1) ?? '') ?? 0;

  /// Asks the phone, each time again because a card may have been added to
  /// Google Wallet meanwhile. Returns true when an answer changed, so the
  /// caller has to build its payment list again.
  static Future<bool> prepare() async {
    if (!Platform.isAndroid) return false;
    if (_webView == null) {
      try {
        final platform = WebViewController().platform;
        _webView =
            platform is AndroidWebViewController &&
            await platform.isWebViewFeatureSupported(
              WebViewFeatureType.paymentRequest,
            );
      } catch (_) {
        _webView = false;
      }
    }
    final List<bool> ready = await Future.wait([
      askGooglePay(testMode: true),
      askGooglePay(testMode: false),
    ]);
    final bool changed =
        ready[0] != _googlePayTest || ready[1] != _googlePayLive;
    _googlePayTest = ready[0];
    _googlePayLive = ready[1];
    return changed;
  }

  /// Google Play services' answer (MainActivity.kt); no answer means no.
  @visibleForTesting
  static Future<bool> askGooglePay({required final bool testMode}) async {
    try {
      return await _channel
              .invokeMethod<bool>('isReady', {'test': testMode})
              .timeout(const Duration(seconds: 5)) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

/// `pending`: the bank has not decided, the customer must not pay again.
enum AfsResult { paid, pending, failed, dismissed }

class AfsCheckout {
  const AfsCheckout({
    required this.checkoutId,
    required this.paymentUrl,
    this.transactionId = '',
    this.alreadyPaid = false,
    this.amount = '',
    this.currency = '',
    this.testMode = true,
    this.googlePayIds = const {},
    this.applePayMerchantId = '',
  });

  AfsCheckout.fromJson(final Map<String, dynamic> json)
    : checkoutId = json['checkout_id']?.toString() ?? '',
      paymentUrl = json['payment_url']?.toString() ?? '',
      transactionId = json['transaction_id']?.toString() ?? '',
      alreadyPaid = json['already_paid'] == true,
      amount = json['amount']?.toString() ?? '',
      currency = json['currency']?.toString() ?? '',
      testMode = json['mode']?.toString() != 'live',
      googlePayIds = json['google_pay'] is Map
          ? Map<String, String>.from(
              (json['google_pay'] as Map).map(
                (final k, final v) => MapEntry(k.toString(), v.toString()),
              ),
            )
          : const {},
      applePayMerchantId = json['apple_pay'] is Map
          ? (json['apple_pay'] as Map)['merchantId']?.toString() ?? ''
          : '';

  final String checkoutId;
  final String paymentUrl;
  final String transactionId;
  final bool alreadyPaid;
  final String amount;
  final String currency;
  final bool testMode;

  /// gatewayMerchantId (AFS entity) and merchantId (Google); both public.
  final Map<String, String> googlePayIds;

  /// Set when the server lets the iPhone use Apple's own sheet; empty keeps
  /// Apple Pay on AFS's page.
  final String applePayMerchantId;
}

/// Apple Pay with Apple's own sheet (iPhone, AppDelegate.swift). Only used
/// when the checkout carries [AfsCheckout.applePayMerchantId].
class AfsApplePay {
  static const MethodChannel _channel = MethodChannel('khidma/apple_pay');

  static bool usable(final AfsCheckout checkout) =>
      Platform.isIOS && checkout.applePayMerchantId.isNotEmpty;

  /// Opens Apple's sheet. Returns the token, or null when the customer closed
  /// it. The sheet stays open until [finish].
  static Future<String?> openSheet(
    final AfsCheckout checkout, {
    final String label = '',
  }) async {
    try {
      final String? token = await _channel.invokeMethod<String>('pay', {
        'merchantId': checkout.applePayMerchantId,
        'amount': checkout.amount,
        'currency': checkout.currency,
        'country': 'AE',
        'label': label.isNotEmpty ? label : 'Khidma Plus',
      });
      if (token == null || token.isEmpty) {
        throw ApiException('Apple Pay failed');
      }
      return token;
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') return null;
      throw ApiException(e.message ?? 'Apple Pay failed');
    }
  }

  /// Closes Apple's sheet with a tick or a cross.
  static Future<void> finish({required final bool success}) async {
    try {
      await _channel.invokeMethod<void>('finish', {'success': success});
    } catch (_) {}
  }
}

/// What the server answered for a Google Pay token.
class AfsGooglePayAnswer {
  const AfsGooglePayAnswer(this.result, {this.bankUrl = ''});

  /// null: the bank wants the customer first, open [bankUrl].
  final AfsResult? result;
  final String bankUrl;
}

/// Google Pay with Google's own button and sheet (Android). The token goes to
/// our server, which pays it at AFS; card details never touch the app.
class AfsGooglePay {
  static const MethodChannel _channel = MethodChannel('khidma/google_pay');
  static const List<String> _networks = ['MASTERCARD', 'VISA'];

  /// Shown on Google's button; must match what the sheet allows.
  static String get buttonMethods => jsonEncode([
    {
      'type': 'CARD',
      'parameters': {
        'allowedAuthMethods': ['PAN_ONLY', 'CRYPTOGRAM_3DS'],
        'allowedCardNetworks': _networks,
      },
    },
  ]);

  @visibleForTesting
  static Map<String, dynamic> request(final AfsCheckout checkout) => {
    'apiVersion': 2,
    'apiVersionMinor': 0,
    'merchantInfo': {
      'merchantName': 'Khidma',
      if ((checkout.googlePayIds['merchantId'] ?? '').isNotEmpty)
        'merchantId': checkout.googlePayIds['merchantId'],
    },
    'allowedPaymentMethods': [
      {
        'type': 'CARD',
        'parameters': {
          'allowedAuthMethods': ['PAN_ONLY', 'CRYPTOGRAM_3DS'],
          'allowedCardNetworks': _networks,
        },
        'tokenizationSpecification': {
          'type': 'PAYMENT_GATEWAY',
          'parameters': {
            'gateway': 'aciworldwide',
            'gatewayMerchantId':
                checkout.googlePayIds['gatewayMerchantId'] ?? '',
          },
        },
      },
    ],
    'transactionInfo': {
      'totalPriceStatus': 'FINAL',
      'totalPrice': checkout.amount,
      'currencyCode': checkout.currency,
      'countryCode': 'AE',
    },
  };

  /// Opens Google's sheet. Returns the token, or null when the customer closed it.
  static Future<String?> openSheet(final AfsCheckout checkout) async {
    if ((checkout.googlePayIds['gatewayMerchantId'] ?? '').isEmpty) {
      throw ApiException('Google Pay is not available');
    }
    try {
      final String? json = await _channel.invokeMethod<String>('pay', {
        'request': jsonEncode(request(checkout)),
        'test': checkout.testMode,
      });
      return tokenOf(json);
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') return null;
      throw ApiException(e.message ?? 'Google Pay failed');
    }
  }

  /// Google's PaymentData JSON → the encrypted token string for AFS.
  @visibleForTesting
  static String? tokenOf(final String? paymentData) {
    if (paymentData == null) return null;
    final Object? data = jsonDecode(paymentData);
    final Object? token = data is Map
        ? (data['paymentMethodData'] as Map?)?['tokenizationData']?['token']
        : null;
    if (token is! String || token.isEmpty) {
      throw ApiException('Google Pay failed');
    }
    return token;
  }
}

class AfsRepository {
  Future<AfsCheckout> openForm() => _checkout(ApiUrl.afsOpenForm, {});

  /// [formId] is the card form the customer filled in. Compare it with the
  /// answer: the server opens a new one when that form has expired.
  Future<AfsCheckout> createCheckout({
    final String? orderId,
    final String? transactionId,
    final String? formId,
  }) => _checkout(ApiUrl.afsCreateCheckout, {
    if (orderId != null) ApiParam.orderId: orderId,
    if (transactionId != null) ApiParam.transactionId: transactionId,
    if (formId != null) ApiParam.checkoutId: formId,
  });

  Future<AfsResult> status(final String transactionId) async {
    try {
      final response = await ApiClient.post(
        url: ApiUrl.afsPaymentStatus,
        parameter: {ApiParam.transactionId: transactionId},
        useAuthToken: true,
      );
      if (response['error'] == false) {
        return resultFrom(response['data']?['payment_status']?.toString());
      }
    } catch (_) {
      // Not knowing is not a failure: the money may have left the card.
    }
    return AfsResult.pending;
  }

  /// Sends Google's token to our server, which pays it at AFS.
  Future<AfsGooglePayAnswer> payWithGooglePay({
    required final String transactionId,
    required final String token,
  }) => _payWithWallet(ApiUrl.afsGooglePay, transactionId, token);

  /// Sends Apple's token to our server, which pays it at AFS.
  Future<AfsGooglePayAnswer> payWithApplePay({
    required final String transactionId,
    required final String token,
  }) => _payWithWallet(ApiUrl.afsApplePay, transactionId, token);

  Future<AfsGooglePayAnswer> _payWithWallet(
    final String url,
    final String transactionId,
    final String token,
  ) async {
    final Map response;
    try {
      response = await ApiClient.post(
        url: url,
        parameter: {
          ApiParam.transactionId: transactionId,
          'payment_token': token,
        },
        useAuthToken: true,
      );
    } catch (_) {
      // The token may have reached AFS: ask, never pay again blindly.
      return AfsGooglePayAnswer(await status(transactionId));
    }
    if (response['error'] != false) {
      throw ApiException(response['message']?.toString() ?? '');
    }
    final Map data = response['data'] as Map? ?? const {};
    final String state = data['payment_status']?.toString() ?? '';
    final String bankUrl = data['bank_url']?.toString() ?? '';
    if (state == 'redirect' && bankUrl.isNotEmpty) {
      return AfsGooglePayAnswer(null, bankUrl: bankUrl);
    }
    return AfsGooglePayAnswer(resultFrom(state));
  }

  static AfsResult resultFrom(final String? status) => switch (status) {
    'success' => AfsResult.paid,
    'failed' => AfsResult.failed,
    _ => AfsResult.pending,
  };

  /// The result page our server sends the web view to; null for any other page.
  static AfsResult? resultOfUrl(final String url) {
    if (!url.startsWith('${baseUrl}app_payment_status')) return null;
    return resultFrom(Uri.tryParse(url)?.queryParameters['payment_status']);
  }

  Future<AfsCheckout> _checkout(
    final String url,
    final Map<String, dynamic> parameter,
  ) async {
    try {
      final response = await ApiClient.post(
        url: url,
        parameter: parameter,
        useAuthToken: true,
      );
      if (response['error'] == false && response['data'] is Map) {
        return AfsCheckout.fromJson(
          Map<String, dynamic>.from(response['data'] as Map),
        );
      }
      throw ApiException(response['message']?.toString() ?? '');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(e.toString());
    }
  }
}

enum AfsFormStatus { idle, loading, ready, error }

/// One AFS page in a web view. The checkout screen keeps it while the customer
/// fills in the card and while it is paid. Only when the bank wants something
/// from the customer (OTP) it goes to the payment screen, shown in full.
class AfsFormController extends ChangeNotifier {
  AfsFormController({this.onFocus});

  final VoidCallback? onFocus;

  AfsFormStatus status = AfsFormStatus.idle;
  static const double _startHeight = 250;
  double height = _startHeight;
  String formId = '';

  /// True while the payment screen shows the web view: one web view cannot be
  /// on two screens.
  bool isLent = false;

  /// True once the web view has left our page, e.g. for the bank's OTP.
  bool isOutside = false;

  /// True from the moment the filled-in card is sent.
  bool isPaying = false;

  /// True once the current page has loaded completely.
  bool _pageLoaded = false;

  /// True while one of the bank's pages is opening. Ends after a few seconds
  /// in any case, so a slow page is never hidden for good.
  bool isBankLoading = false;
  Timer? _bankTimer;

  void _setBankLoading(final bool loading) {
    _bankTimer?.cancel();
    if (loading) {
      _bankTimer = Timer(
        const Duration(seconds: 8),
        () => _setBankLoading(false),
      );
    }
    if (isBankLoading == loading) return;
    isBankLoading = loading;
    _notify();
  }

  /// Checks in a row that found the bank waiting on the current page.
  int _waiting = 0;

  WebViewController? _web;
  Completer<bool>? _check;
  Completer<void>? _paying;
  Completer<AfsResult> _result = Completer<AfsResult>();
  Timer? _loadTimer;
  int _load = 0;
  bool _disposed = false;

  Future<AfsResult> get result => _result.future;

  WebViewController get web => _web ??= _createWebView();

  WebViewController _createWebView() {
    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'KhidmaAfs',
        onMessageReceived: (final message) => onMessage(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (final request) =>
              request.isMainFrame && _handleUrl(request.url)
              ? NavigationDecision.prevent
              : NavigationDecision.navigate,
          onPageStarted: (final url) {
            if (!_handleUrl(url)) _setBankLoading(isOutside);
          },
          onPageFinished: (_) {
            _pageLoaded = true;
            _setBankLoading(false);
          },
          onWebResourceError: (final error) {
            if ((error.isForMainFrame ?? false) &&
                status == AfsFormStatus.loading) {
              _setStatus(AfsFormStatus.error);
            }
          },
        ),
      );
    final platform = controller.platform;
    if (platform is AndroidWebViewController && AfsWallets.googlePayInWebView) {
      platform.setPaymentRequestEnabled(true);
    }
    return controller;
  }

  bool _handleUrl(final String url) {
    final AfsResult? found = AfsRepository.resultOfUrl(url);
    if (found != null) {
      if (!_result.isCompleted) _result.complete(found);
      return true;
    }
    _pageLoaded = false;
    _waiting = 0;
    final bool outside =
        url.startsWith('http') && !url.startsWith(baseUrl.split('/api/').first);
    if (outside != isOutside) {
      isOutside = outside;
      _notify();
    }
    return false;
  }

  /// Opens an empty card form that has no booking yet.
  Future<void> openForm({required final bool arabic}) async {
    final int load = ++_load;
    // After a payment the old web view was moved between two screens and can
    // stay blank, so a new form always gets a new one.
    if (formId.isNotEmpty) {
      _web = null;
      formId = '';
      height = _startHeight;
    }
    isPaying = false;
    _setStatus(AfsFormStatus.loading);
    try {
      final AfsCheckout form = await AfsRepository().openForm();
      if (load != _load || _disposed) return;
      formId = form.checkoutId;
      _open(pageUrl(form.paymentUrl, AfsMethod.card, arabic, ownButton: false));
    } catch (_) {
      if (load == _load) _setStatus(AfsFormStatus.error);
    }
  }

  /// Opens a checkout that already has its booking; AFS's page has the button.
  void openCheckout(
    final AfsCheckout checkout,
    final String type, {
    required final bool arabic,
  }) {
    _load++;
    _setStatus(AfsFormStatus.loading);
    _open(pageUrl(checkout.paymentUrl, type, arabic, ownButton: true));
  }

  /// The bank's own check for a Google Pay payment; the customer is already
  /// paying, so it is shown at once.
  void openBank(final String url) {
    _load++;
    _loadTimer?.cancel();
    isPaying = true;
    isOutside = false;
    if (_result.isCompleted) _result = Completer<AfsResult>();
    _setStatus(AfsFormStatus.ready);
    _setBankLoading(true);
    web.loadRequest(Uri.parse(url));
  }

  static Uri pageUrl(
    final String url,
    final String type,
    final bool arabic, {
    required final bool ownButton,
  }) {
    final Uri uri = Uri.parse(url);
    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        'lang': arabic ? 'ar' : 'en',
        'method': AfsMethod.pageName(type),
        if (!ownButton) 'button': '0',
      },
    );
  }

  void _open(final Uri url) {
    isOutside = false;
    if (_result.isCompleted) _result = Completer<AfsResult>();
    _loadTimer?.cancel();
    _loadTimer = Timer(const Duration(seconds: 30), () {
      if (status == AfsFormStatus.loading) _setStatus(AfsFormStatus.error);
    });
    web.loadRequest(url);
  }

  @visibleForTesting
  void onMessage(final String message) {
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(jsonDecode(message) as Map);
    } catch (_) {
      return;
    }
    switch (data['event']) {
      case 'ready':
        _loadTimer?.cancel();
        _setStatus(AfsFormStatus.ready);
      case 'height':
        final double value = (data['value'] as num?)?.toDouble() ?? 0;
        if (value > 0 && value != height) {
          height = value;
          _notify();
        }
      case 'focus':
        onFocus?.call();
      case 'valid':
        _finishCheck(true);
      case 'invalid':
        _finishCheck(false);
      case 'paying':
        if (_paying?.isCompleted == false) _paying!.complete();
      case 'error':
        _finishCheck(false);
        _setStatus(AfsFormStatus.error);
    }
  }

  void _finishCheck(final bool valid) {
    if (_check?.isCompleted == false) _check!.complete(valid);
  }

  /// Lets AFS check the card fields. Nothing is sent; mistakes are shown in the
  /// form.
  Future<bool> check() async {
    if (status != AfsFormStatus.ready) return false;
    _check = Completer<bool>();
    try {
      await web.runJavaScript('khidmaCheck()');
      return await _check!.future.timeout(const Duration(seconds: 5));
    } catch (_) {
      return false;
    }
  }

  /// Sends the card to AFS. False when the form did not take the payment, so
  /// nothing was charged.
  Future<bool> pay() async {
    _paying = Completer<void>();
    try {
      await web.runJavaScript('khidmaPay()');
      await _paying!.future.timeout(const Duration(seconds: 8));
      return true;
    } catch (_) {
      return false;
    }
  }

  static const Duration _tick = Duration(milliseconds: 500);

  /// A bank frame inside our own page; AFS's card fields are far smaller.
  static const String _bankFrameScript =
      "[].some.call(document.querySelectorAll('iframe'), function (f) {"
      ' var r = f.getBoundingClientRect();'
      ' return r.width >= 200 && r.height >= 150'
      " && getComputedStyle(f).visibility !== 'hidden'; }) ? 1 : 0";

  /// Pays with the filled-in card while the checkout page stays open. Returns
  /// null when the bank needs the customer, so its page has to be shown.
  Future<AfsResult?> payInPlace(final String transactionId) async {
    isPaying = true;
    _notify();
    if (!await pay()) {
      // The form may have sent the card without telling us, so ask.
      return AfsRepository().status(transactionId);
    }
    _waiting = 0;
    // 25 seconds at most: the customer is never stuck without a way out.
    for (int i = 0; i < 50 && !_disposed; i++) {
      await Future.any<void>([result, Future<void>.delayed(_tick)]);
      if (_result.isCompleted) return result;
      // Payments without an OTP also pass quickly through the bank's pages, so
      // only a page that stays counts.
      final bool waits = await _bankIsWaiting();
      _waiting = waits ? _waiting + 1 : 0;
      if (_waiting >= (isOutside ? 4 : 2)) break;
    }
    return _result.isCompleted ? result : null;
  }

  Future<bool> _bankIsWaiting() async {
    if (isOutside) return _pageLoaded;
    try {
      final Object found = await web
          .runJavaScriptReturningResult(_bankFrameScript)
          .timeout(const Duration(seconds: 1));
      return const ['1', '1.0', 'true'].contains(found.toString());
    } catch (_) {
      return false;
    }
  }

  /// AFS shows the bank in a frame of our card page: without the form's blue
  /// edge it fills the payment screen.
  static const String _fullBankPage =
      "var b = document.querySelector('.box'); if (b) {"
      " b.style.padding = '0'; b.style.background = '#fff'; }";

  void lend(final bool lent) {
    if (lent && isPaying && !isOutside) {
      unawaited(web.runJavaScript(_fullBankPage).catchError((_) {}));
    }
    isLent = lent;
    _notify();
  }

  void _setStatus(final AfsFormStatus value) {
    status = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadTimer?.cancel();
    _bankTimer?.cancel();
    super.dispose();
  }
}
