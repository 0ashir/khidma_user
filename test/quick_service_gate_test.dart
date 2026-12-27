import 'dart:io';

import 'package:e_demand/app/generalImports.dart' hide File, Platform;
import 'package:e_demand/ui/screens/quickService/quickServiceFormScreen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Sends every API call to a server inside the test, never to the real one.
class _LocalServer extends HttpOverrides {
  _LocalServer(this.port);

  final int port;

  @override
  HttpClient createHttpClient(final SecurityContext? context) =>
      super.createHttpClient(context)
        ..connectionFactory = (final _, final _, final _) =>
            Socket.startConnect(InternetAddress.loopbackIPv4, port);
}

Map<String, dynamic> _on(final String category) => {
  'enabled': 1,
  'category_id': category,
  'currency_symbol': 'AED',
  'rate_without_materials': 25,
  'rate_with_materials': 35,
  'today': '2026-12-26',
  'now_time': '10:00',
};

void main() {
  int status = 200;
  int calls = 0;
  Map<String, dynamic> data = {};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    server.listen((final request) async {
      calls++;
      await request.drain<void>();
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': false, 'message': '', 'data': data}));
      await request.response.close();
    });
    HttpOverrides.global = _LocalServer(server.port);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) => Completer<Object?>().future,
        );
    Hive.init(Directory.systemTemp.createTempSync('gate').path);
    for (final box in [
      HiveRepository.authStatusBoxKey,
      HiveRepository.userDetailBoxKey,
      HiveRepository.languageBoxKey,
    ]) {
      await Hive.openBox(box);
    }
  });

  bool? handled;

  Future<void> settle(final WidgetTester tester) async {
    for (int i = 0; i < 14; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> run(
    final WidgetTester tester,
    final String category,
    final Future<void> Function() then,
  ) async {
    handled = null;
    calls = 0;
    await http.runWithClient(
      () => tester.runAsync(() async {
        await Hive.box(HiveRepository.authStatusBoxKey).clear();
        await AppLocalization.preloadBundled();
        final outfit = File(
          'store_screenshots/source/fonts/Outfit-Variable.ttf',
        ).readAsBytesSync();
        for (final w in ['regular', '500', '600', '700', '800']) {
          await (FontLoader(
            'Outfit_$w',
          )..addFont(Future.value(ByteData.view(outfit.buffer)))).load();
        }
        await tester.pumpWidget(
          MaterialApp(
            theme: buildKigenTheme(Brightness.light),
            localizationsDelegates: const [
              AppLocalization.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (final context) => TextButton(
                onPressed: () async =>
                    handled = await QuickServiceFormScreen.openIfQuickCategory(
                      context,
                      category,
                    ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('open'));
        await settle(tester);
        await then();
      }),
      () => MockClient((final _) => Completer<http.Response>().future),
    );
  }

  testWidgets('opens the form and remembers the category', (tester) async {
    status = 200;
    data = _on('3');
    await run(tester, '3', () async {
      expect(find.byType(QuickServiceFormScreen), findsOneWidget);
      expect(handled, isTrue);
      expect(
        Hive.box(
          HiveRepository.authStatusBoxKey,
        ).get(HiveRepository.quickServiceCategoryKey),
        '3',
      );
    });
  });

  testWidgets('says so where the service is not available', (tester) async {
    status = 200;
    data = {'enabled': 0};
    await run(tester, '3', () async {
      expect(find.text('Not available in your area'), findsOneWidget);
      await tester.tap(find.text('Back to home'));
      await settle(tester);
      expect(find.text('open'), findsOneWidget);
      expect(handled, isTrue);
    });
  });

  testWidgets('a failed check can be tried again', (tester) async {
    status = 500;
    data = _on('3');
    await run(tester, '3', () async {
      expect(find.text('Could not load'), findsOneWidget);
      expect(handled, isNull);
      status = 200;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.byType(QuickServiceFormScreen), findsOneWidget);
    });
  });

  testWidgets('other categories open normally, without a request', (
    tester,
  ) async {
    await run(tester, '18', () async {
      expect(handled, isFalse);
      expect(calls, 0);
    });
  });

  testWidgets('follows the server when the category was moved', (tester) async {
    status = 200;
    data = _on('18');
    await run(tester, '3', () async {
      expect(handled, isFalse);
      expect(HiveRepository.quickServiceCategoryId, '18');
    });
  });
}
