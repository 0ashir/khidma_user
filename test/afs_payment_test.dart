// ignore_for_file: depend_on_referenced_packages
import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/category/widgets/bookingModeToggle.dart';
import 'package:e_demand/ui/screens/checkout/widgets/afsCardForm.dart';
import 'package:e_demand/ui/screens/checkout/widgets/paymentMethodSelector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// Stands in for the phone's web view: records the scripts the app runs and
/// lets a test play the part of the AFS page.
class FakeWeb extends WebViewPlatform {
  final List<String> scripts = [];
  final List<Uri> opened = [];
  FakeNavigation? navigation;
  int bankFrame = 0;
  void Function(JavaScriptMessage)? bridge;
  void Function(String script)? onScript;

  void event(final String name, [final num? value]) => bridge!(
    JavaScriptMessage(message: jsonEncode({'event': name, 'value': value})),
  );

  @override
  PlatformWebViewController createPlatformWebViewController(
    final PlatformWebViewControllerCreationParams params,
  ) => FakeController(params, this);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    final PlatformNavigationDelegateCreationParams params,
  ) => navigation = FakeNavigation(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    final PlatformWebViewWidgetCreationParams params,
  ) => FakeWebWidget(params);
}

class FakeWebWidget extends PlatformWebViewWidget {
  FakeWebWidget(super.params) : super.implementation();

  @override
  Widget build(final BuildContext context) =>
      const SizedBox.expand(key: Key('web'));
}

class FakeNavigation extends PlatformNavigationDelegate {
  FakeNavigation(super.params) : super.implementation();

  late NavigationRequestCallback request;
  late PageEventCallback started;
  late PageEventCallback finished;

  @override
  Future<void> setOnNavigationRequest(
    final NavigationRequestCallback c,
  ) async => request = c;
  @override
  Future<void> setOnPageStarted(final PageEventCallback c) async => started = c;
  @override
  Future<void> setOnPageFinished(final PageEventCallback c) async =>
      finished = c;
  @override
  Future<void> setOnProgress(final ProgressCallback c) async {}
  @override
  Future<void> setOnWebResourceError(final WebResourceErrorCallback c) async {}
}

class FakeController extends PlatformWebViewController {
  FakeController(super.params, this.web) : super.implementation();

  final FakeWeb web;

  @override
  Future<void> setJavaScriptMode(final JavaScriptMode m) async {}
  @override
  Future<void> setBackgroundColor(final Color c) async {}
  @override
  Future<void> setPlatformNavigationDelegate(
    final PlatformNavigationDelegate d,
  ) async {}
  @override
  Future<void> addJavaScriptChannel(final JavaScriptChannelParams p) async =>
      web.bridge = p.onMessageReceived;
  @override
  Future<void> loadRequest(final LoadRequestParams p) async =>
      web.opened.add(p.uri);
  @override
  Future<Object> runJavaScriptReturningResult(final String script) async =>
      web.bankFrame;
  @override
  Future<void> runJavaScript(final String script) async {
    web.scripts.add(script);
    web.onScript?.call(script);
  }
}

PaymentGatewaysSettings settings({
  required final List<Map<String, dynamic>> gateways,
}) => PaymentGatewaysSettings.fromJson({'stripe_status': 'enable'}).withCountry(
  CountrySettings.fromJson({
    'currency': 'AED',
    'payment_gateway_setting': '1',
    'cod_setting': '1',
    'payment_gateways': gateways,
  }),
);

void main() {
  late FakeWeb web;

  late Directory storage;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = await Directory.systemTemp.createTemp('afs-test');
    Hive.init(storage.path);
    await Hive.openBox(HiveRepository.languageBoxKey);
    await AppLocalization.preloadBundled();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  setUp(() => WebViewPlatform.instance = web = FakeWeb());

  const checkout = AfsCheckout(
    checkoutId: 'ABC',
    paymentUrl: '${baseUrl}afs_payment_page?checkout_id=ABC&integrity=x%2By',
    transactionId: '7',
  );

  test('the easiest payment choice is marked until the customer picks one', () {
    List<Map<String, dynamic>> list(final List<String> types) => [
      for (final type in types) {'paymentType': type},
    ];
    String pick(
      final List<String> types, {
      String? current,
      bool chosen = false,
    }) => defaultPaymentMethod(list(types), current: current, chosen: chosen);
    const all = [AfsMethod.googlePay, AfsMethod.card, 'cod'];
    expect(
      pick([AfsMethod.applePay, AfsMethod.card, 'cod']),
      AfsMethod.applePay,
    );
    // Google Pay is found a moment after the card was marked.
    expect(pick(all, current: AfsMethod.card), AfsMethod.googlePay);
    expect(pick(all, current: AfsMethod.card, chosen: true), AfsMethod.card);
    expect(pick([AfsMethod.card, 'cod']), AfsMethod.card);
    expect(pick(['cod']), 'cod');
    expect(pick(['cod'], current: AfsMethod.card, chosen: true), 'cod');
    expect(pick([]), 'cod');
  });

  group('settings', () {
    test('only the methods switched on in the panel are offered', () {
      final merged = settings(
        gateways: [
          {'gateway': 'stripe'},
          {'gateway': 'afs', 'cards': '1', 'applepay': '1', 'googlepay': '0'},
        ],
      );
      expect(merged.afsMethods, [AfsMethod.applePay, AfsMethod.card]);
    });

    test('AFS off leaves the other gateways as they were', () {
      final merged = settings(
        gateways: [
          {'gateway': 'stripe'},
        ],
      );
      expect(merged.afsMethods, isEmpty);
      expect(merged.stripeStatus, 'enable');
    });

    test('a wallet the phone cannot open is hidden', () {
      const all = [AfsMethod.applePay, AfsMethod.googlePay, AfsMethod.card];
      expect(
        SystemSettingCubit.afsMethodsForPhone(
          all,
          applePayReady: false,
          googlePayReady: true,
        ),
        [AfsMethod.googlePay, AfsMethod.card],
      );
      expect(AfsWallets.iosMajorVersion('Version 16.4 (Build 20E247)'), 16);
    });

    test('Google Pay needs a yes from Google for the mode in use', () async {
      const channel = MethodChannel('khidma/google_pay');
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (final call) async => (call.arguments as Map)['test'],
      );
      expect(await AfsWallets.askGooglePay(testMode: true), isTrue);
      expect(await AfsWallets.askGooglePay(testMode: false), isFalse);
      // Phones without Google Play services give an error.
      messenger.setMockMethodCallHandler(
        channel,
        (final _) async => throw PlatformException(code: 'x'),
      );
      expect(await AfsWallets.askGooglePay(testMode: true), isFalse);
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('every choice is sent to the API as afs', () {
      expect(AfsMethod.apiName(AfsMethod.applePay), 'afs');
      expect(AfsMethod.apiName('cod'), 'cod');
    });
  });

  test('only our own result page counts as a result', () {
    AfsResult? of(final String url) => AfsRepository.resultOfUrl(url);
    expect(
      of('${baseUrl}app_payment_status?payment_status=success'),
      AfsResult.paid,
    );
    expect(
      of('${baseUrl}app_payment_status?payment_status=failed'),
      AfsResult.failed,
    );
    expect(of('${baseUrl}app_payment_status'), AfsResult.pending);
    expect(of('https://bank.example/?payment_status=success'), isNull);
  });

  test('page address keeps the AFS values and adds the language', () {
    final uri = AfsFormController.pageUrl(
      checkout.paymentUrl,
      AfsMethod.card,
      true,
      ownButton: false,
    );
    expect(uri.queryParameters, {
      'checkout_id': 'ABC',
      'integrity': 'x+y',
      'lang': 'ar',
      'method': 'cards',
      'button': '0',
    });
  });

  testWidgets('card check answers from the form', (final tester) async {
    final form = AfsFormController()
      ..openCheckout(checkout, AfsMethod.card, arabic: false);
    expect(await form.check(), isFalse, reason: 'form not loaded yet');
    web.event('ready');
    web.onScript = (_) => web.event('invalid');
    expect(await form.check(), isFalse);
    web.onScript = (_) => web.event('valid');
    expect(await form.check(), isTrue);
    expect(web.scripts, everyElement('khidmaCheck()'));
    form.dispose();
  });

  Future<List<AfsResult>> openScreen(
    final WidgetTester tester,
    final AfsFormController form,
  ) async {
    final List<AfsResult> results = [];
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppThemeCubit(SettingRepository()),
        child: MaterialApp(
          theme: ThemeData(extensions: [KigenColors.light()]),
          localizationsDelegates: const [AppLocalization.delegate],
          home: Builder(
            builder: (final context) => TextButton(
              onPressed: () async => results.add(
                await AfsPaymentScreen.open(
                  context,
                  controller: form,
                  transactionId: '7',
                  amount: 'AED 872',
                  payee: 'Reflect Technology',
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return results;
  }

  Future<AfsFormController> filledForm(final WidgetTester tester) async {
    web.onScript = (final script) {
      if (script == 'khidmaPay()') web.event('paying');
    };
    final form = AfsFormController()
      ..openCheckout(checkout, AfsMethod.card, arabic: false);
    web.event('ready');
    return form;
  }

  String resultUrl(final String status) =>
      '${baseUrl}app_payment_status?order_id=1&payment_status=$status';

  for (final (status, expected) in [
    ('success', AfsResult.paid),
    ('failed', AfsResult.failed),
  ]) {
    testWidgets('card without an OTP finishes on checkout: $status', (
      final tester,
    ) async {
      final form = await filledForm(tester);
      Object? answer = 'waiting';
      unawaited(form.payInPlace('7').then((final r) => answer = r));
      await tester.pump(const Duration(seconds: 4));
      expect(form.isPaying, isTrue);
      // Two bank pages that pass by on their own.
      for (int i = 0; i < 2; i++) {
        web.navigation!.started('https://eu-test.oppwa.com/step$i');
        web.navigation!.finished('https://eu-test.oppwa.com/step$i');
        await tester.pump(const Duration(seconds: 1));
      }
      expect(answer, 'waiting');
      web.navigation!.started(resultUrl(status));
      await tester.pump();
      expect(answer, expected);
      await tester.pump(const Duration(seconds: 40));
      form.dispose();
    });
  }

  testWidgets('form is blurred with a loader for the whole payment', (
    final tester,
  ) async {
    final form = await filledForm(tester);
    web.event('height', 250);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [KigenColors.light()]),
        localizationsDelegates: const [AppLocalization.delegate],
        home: Scaffold(
          body: SizedBox(
            width: 340,
            child: RepaintBoundary(
              key: const Key('shot'),
              child: AfsCardForm(controller: form),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ImageFiltered), findsNothing);
    unawaited(form.payInPlace('7'));
    void covered() {
      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(find.byType(CustomCircularProgressIndicator), findsOneWidget);
    }

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    covered();
    if (Platform.environment['SHOT'] case final String path) {
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile(Uri.file(path)),
      );
    }
    web.navigation!.started('https://eu-test.oppwa.com/pay');
    web.navigation!.finished('https://eu-test.oppwa.com/pay');
    await tester.pump(const Duration(milliseconds: 300));
    covered();
    expect(tester.getSize(find.byType(AfsCardForm)).height, 254);
    web.navigation!.started(resultUrl('success'));
    await tester.pump(const Duration(seconds: 40));
    form.dispose();
  });

  testWidgets('bank page that waits for the customer is shown', (
    final tester,
  ) async {
    final form = await filledForm(tester);
    Object? answer = 'waiting';
    unawaited(form.payInPlace('7').then((final r) => answer = r));
    await tester.pump();
    web.navigation!.started('https://acs.bank.example/otp');
    web.navigation!.finished('https://acs.bank.example/otp');
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(answer, isNull);

    final results = await openScreen(tester, form);
    expect(form.isLent, isTrue);
    expect(find.byKey(const Key('web')), findsOneWidget);
    expect(find.byType(CustomCircularProgressIndicator), findsNothing);
    expect(find.text('AED 872'), findsOneWidget);
    expect(find.text('Verify your payment'), findsOneWidget);
    if (Platform.environment['SHOT_BANK'] case final String path) {
      await expectLater(
        find.byType(AfsPaymentScreen),
        matchesGoldenFile(Uri.file(path)),
      );
    }
    // The keyboard gets the room of the summary; the page itself stays.
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.reset);
    final page = tester.element(find.byKey(const Key('web')));
    await tester.pump();
    expect(find.text('AED 872'), findsNothing);
    expect(tester.element(find.byKey(const Key('web'))), same(page));
    // The bank's next page: our loader until it is there, 8 seconds at most.
    web.navigation!.started('https://acs.bank.example/check');
    await tester.pump();
    expect(find.byType(CustomCircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    expect(find.byType(CustomCircularProgressIndicator), findsNothing);
    final decision = await web.navigation!.request(
      NavigationRequest(url: resultUrl('success'), isMainFrame: true),
    );
    expect(decision, NavigationDecision.prevent);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(results, [AfsResult.paid]);
    expect(find.text('go'), findsOneWidget);
    await tester.pump(const Duration(seconds: 40));
    form.dispose();
  });

  testWidgets('bank frame inside our page, or no answer, is shown', (
    final tester,
  ) async {
    for (final (frame, seconds) in [(1, 3), (0, 30)]) {
      web.bankFrame = frame;
      final form = await filledForm(tester);
      Object? answer = 'waiting';
      unawaited(form.payInPlace('7').then((final r) => answer = r));
      for (int i = 0; i < seconds * 2; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(answer, isNull);
      await tester.pump(const Duration(seconds: 40));
      form.dispose();
    }
  });

  test('a new form after a payment never reuses the old web view', () {
    final form = AfsFormController()..formId = 'USED';
    final old = form.web;
    // The request itself cannot succeed here; the web view is replaced first.
    unawaited(form.openForm(arabic: false));
    expect(identical(form.web, old), isFalse);
    form.dispose();
  });

  testWidgets('card form moves above a keyboard that opens slowly', (
    final tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 850);
    addTearDown(tester.view.reset);
    final area = GlobalKey<AboveKeyboardState>();
    const bar = Key('bar');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 134),
            child: Column(
              children: [
                const SizedBox(height: 900),
                AboveKeyboard(
                  key: area,
                  child: const SizedBox(height: 250, width: 300),
                ),
                const SizedBox(height: 76),
              ],
            ),
          ),
          bottomSheet: const SizedBox(key: bar, height: 110, width: 400),
        ),
      ),
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    // The web page reports the tap long before the keyboard is open.
    area.currentState!.show();
    await tester.pump(const Duration(milliseconds: 400));
    for (double inset = 30; inset <= 300; inset += 30) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    final Rect form = tester.getRect(find.byKey(area));
    expect(form.top, greaterThanOrEqualTo(0));
    expect(form.bottom, lessThanOrEqualTo(tester.getRect(find.byKey(bar)).top));
  });

  testWidgets('touching the card form takes the focus from other fields', (
    final tester,
  ) async {
    final other = FocusNode();
    final inside = FocusNode();
    addTearDown(other.dispose);
    addTearDown(inside.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: other),
              AboveKeyboard(
                child: Column(
                  children: [
                    TextField(focusNode: inside),
                    const ColoredBox(
                      key: Key('card'),
                      color: Colors.white,
                      child: SizedBox(height: 100, width: 300),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    other.requestFocus();
    await tester.pump();
    expect(other.hasFocus, isTrue);
    await tester.tap(find.byKey(const Key('card')));
    await tester.pump();
    expect(other.hasFocus, isFalse);
    // Its own fields keep the focus.
    inside.requestFocus();
    await tester.pump();
    await tester.tap(find.byKey(const Key('card')));
    await tester.pump();
    expect(inside.hasFocus, isTrue);
  });

  testWidgets('card form opens only under the selected bank card', (
    final tester,
  ) async {
    String selected = AfsMethod.applePay;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [KigenColors.light()]),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          AppLocalization.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: StatefulBuilder(
            builder: (final context, final setState) {
              update = setState;
              return PaymentMethodSelector(
                methods: const [
                  {'paymentType': AfsMethod.applePay},
                  {'paymentType': AfsMethod.card},
                  {'paymentType': 'cod'},
                ],
                selectedMethod: selected,
                cardForm: const Text('FORM'),
                onSelected: (final type) => update(() => selected = type),
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('FORM'), findsNothing);
    expect(find.text('بطاقة بنكية'), findsOneWidget);
    await tester.tap(find.text('بطاقة بنكية'));
    await tester.pump();
    expect(selected, AfsMethod.card);
    expect(find.text('FORM'), findsOneWidget);
  });

  testWidgets('Arabic is recognised from the language chosen in the app', (
    final tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'), // ignored, as in the real app
        localizationsDelegates: const [
          AppLocalization.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (final c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final box = Hive.box(HiveRepository.languageBoxKey);
    expect(isArabicApp(context), isFalse);
    await tester.runAsync(
      () => box.put(HiveRepository.currentLanguageKey, {
        'id': '2',
        'language': 'Arabic',
        'code': 'ar',
        'is_rtl': '1',
      }),
    );
    expect(isArabicApp(context), isTrue);
    expect(afsText(context, 'googlePay'), 'جوجل باي');
    expect(BookingStatusChip.labelFor(context, 'on_the_way'), matches('[ء-ي]'));
    BookingModeSelection.setScheduled('2030-01-04', '10:00:00');
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: ThemeData(extensions: [KigenColors.light()]),
        localizationsDelegates: const [
          AppLocalization.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: BookingModeToggle(onChanged: () {})),
      ),
    );
    await tester.pump();
    expect(find.textContaining('يناير'), findsOneWidget);
    await tester.runAsync(() => box.delete(HiveRepository.currentLanguageKey));
  });

  test('Google Pay sheet request and token', () {
    final AfsCheckout checkout = AfsCheckout.fromJson({
      'checkout_id': 'abc',
      'transaction_id': '7',
      'amount': '126.00',
      'currency': 'AED',
      'mode': 'test',
      'google_pay': {'gatewayMerchantId': 'ENT1', 'merchantId': 'BCR2'},
    });
    expect(checkout.testMode, isTrue);
    final Map<String, dynamic> request = AfsGooglePay.request(checkout);
    final Map method = (request['allowedPaymentMethods'] as List).first as Map;
    expect(method['tokenizationSpecification']['parameters'], {
      'gateway': 'aciworldwide',
      'gatewayMerchantId': 'ENT1',
    });
    expect(request['merchantInfo']['merchantId'], 'BCR2');
    expect(request['transactionInfo']['totalPrice'], '126.00');
    expect(
      AfsGooglePay.tokenOf(
        '{"paymentMethodData":{"tokenizationData":{"token":"{\\"a\\":1}"}}}',
      ),
      '{"a":1}',
    );
    expect(AfsGooglePay.tokenOf(null), isNull);
    expect(() => AfsGooglePay.tokenOf('{}'), throwsA(isA<ApiException>()));
  });
}
