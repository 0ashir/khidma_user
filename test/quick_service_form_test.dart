import 'dart:io';
import 'dart:ui' as ui;

import 'package:e_demand/app/generalImports.dart' hide File, Platform;
import 'package:e_demand/data/model/quickService/quickServiceModels.dart';
import 'package:e_demand/ui/screens/quickService/quickServiceCalendar.dart';
import 'package:e_demand/ui/screens/quickService/quickServiceFormScreen.dart';
import 'package:e_demand/ui/screens/quickService/quickServiceWidgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// --dart-define=QS_PNG=<folder> also saves a picture of the form.
const String _pictureFolder = String.fromEnvironment('QS_PNG');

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

final String _addresses = jsonEncode({
  'error': false,
  'data': [
    for (final id in ['1', '2'])
      {
        'id': id,
        'type': 'apartment',
        'address': '335, Apt 0, Al Fakhama Street',
        'is_default': id == '1' ? '1' : '0',
      },
  ],
});

QuickServiceConfig _config({final int maxHours = 8}) =>
    QuickServiceConfig.fromJson({
      'category_id': '1',
      'currency_symbol': 'AED',
      'currency_decimal_places': 0,
      'rate_without_materials': 25,
      'rate_with_materials': 35,
      'max_hours': maxHours,
      'today': '2026-12-26',
      'now_time': '10:00',
    });

/// The hour chips; the day, period and time chips have a key.
final Finder _hourChips = find.byWidgetPredicate(
  (final w) => w is QsChip && w.key == null,
);

void main() {
  final List<String> slotRequests = [];
  List<String> freeTimes = [];
  bool slotsDown = false;
  Map<String, dynamic>? quote;

  setUp(() {
    slotRequests.clear();
    slotsDown = false;
    quote = null;
    freeTimes = ['08:00', '08:30', '09:00', '09:30', '11:30', '13:00', '17:30'];
  });

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    server.listen((final request) async {
      final String body = utf8.decode(
        await request.expand((final b) => b).toList(),
      );
      if (request.uri.path.endsWith('quick_service_quote')) {
        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'error': quote == null,
              'message': '',
              'data': quote ?? {},
            }),
          );
        await request.response.close();
        return;
      }
      final bool slots = request.uri.path.endsWith('quick_service_slots');
      if (slots) slotRequests.add(body);
      request.response
        ..headers.contentType = ContentType.json
        ..statusCode = slots && slotsDown ? 404 : 200
        ..write(
          slots
              ? jsonEncode({
                  'error': false,
                  'data': {'slots': freeTimes},
                })
              : _addresses,
        );
      await request.response.close();
    });
    HttpOverrides.global = _LocalServer(server.port);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) => Completer<Object?>().future,
        );
    Hive.init(Directory.systemTemp.createTempSync('quick').path);
    for (final box in [
      HiveRepository.authStatusBoxKey,
      HiveRepository.themeBoxKey,
      HiveRepository.userDetailBoxKey,
      HiveRepository.languageBoxKey,
      HiveRepository.placesBoxKey,
    ]) {
      await Hive.openBox(box);
    }
    await Hive.box(
      HiveRepository.authStatusBoxKey,
    ).put(HiveRepository.isAuthenticatedKey, true);
  });

  Future<void> pump(
    final WidgetTester tester,
    final double width,
    final String language, {
    final int maxHours = 8,
  }) async {
    await tester.runAsync(() async {
      await AppLocalization.preloadBundled();
      final outfit = File(
        'store_screenshots/source/fonts/Outfit-Variable.ttf',
      ).readAsBytesSync();
      if (_pictureFolder.isNotEmpty) {
        final icons = File(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
        ).readAsBytesSync();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.view(icons.buffer)))).load();
      }
      for (final w in ['regular', '500', '600', '700', '800']) {
        await (FontLoader(
          'Outfit_$w',
        )..addFont(Future.value(ByteData.view(outfit.buffer)))).load();
      }
    });
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(width * 2, 1600);
    addTearDown(tester.view.reset);
    await http.runWithClient(
      // In real time, so that the address request can finish.
      () => tester.runAsync(() async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('picture'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildKigenTheme(Brightness.light),
              locale: Locale(language),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalization.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: QuickServiceFormScreen(config: _config(maxHours: maxHours)),
            ),
          ),
        );
        for (int i = 0; i < 16; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }),
      // Font downloads never finish; the fonts are loaded above.
      () => MockClient((final _) => Completer<http.Response>().future),
    );
  }

  for (final double width in [320, 360, 412]) {
    for (final String language in ['en', 'ar']) {
      testWidgets('form fits at $width in $language', (tester) async {
        await pump(tester, width, language);
        expect(tester.takeException(), isNull);

        final chips = _hourChips;
        expect(chips, findsNWidgets(7));
        expect({
          for (int i = 0; i < 7; i++) tester.getTopLeft(chips.at(i)).dy,
        }, hasLength(1));
        for (int i = 0; i < 7; i++) {
          final Rect r = tester.getRect(chips.at(i));
          expect(r.left >= 22 && r.right <= width - 22, isTrue);
        }

        final cards = find.byType(QsOptionCard);
        expect(cards, findsNWidgets(2));
        expect(tester.getSize(cards.at(0)), tester.getSize(cards.at(1)));

        // The button takes the whole width of the bar.
        expect(tester.getSize(find.byType(QsPrimaryButton)).width, width - 32);

        if (_pictureFolder.isNotEmpty) {
          await tester.runAsync(() async {
            final image = await tester
                .renderObject<RenderRepaintBoundary>(
                  find.byKey(const Key('picture')),
                )
                .toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File(
              '$_pictureFolder/qs_${width.toInt()}_$language.png',
            ).writeAsBytesSync(data!.buffer.asUint8List());
          });
        }

        // The choices still drive the price.
        await tester.tap(cards.at(1));
        await tester.pump();
        await tester.tap(chips.at(6));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.scrollUntilVisible(
          find.textContaining('335, Apt 0'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('AED 280'), findsWidgets);
      });
    }
  }

  testWidgets('more hours than fit stay in one row', (tester) async {
    await pump(tester, 360, 'en', maxHours: 14);
    expect(tester.takeException(), isNull);
    final chips = _hourChips;
    expect(tester.getTopLeft(chips.first).dy, tester.getTopLeft(chips.last).dy);
  });

  Finder key(final String k) => find.byKey(ValueKey(k));

  /// Real time for the answer of the test server.
  Future<void> answer(final WidgetTester tester) => tester.runAsync(() async {
    for (int i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 100));
    }
  });

  testWidgets('shows the free times of one part of the day', (tester) async {
    await pump(tester, 360, 'en');
    expect(slotRequests, hasLength(1));
    expect(find.text('8:00'), findsOneWidget);
    expect(find.text('1:00'), findsNothing);
    // Not free: never offered.
    expect(key('qsTime10:00'), findsNothing);

    await tester.tap(find.text('Afternoon'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('8:00'), findsNothing);
    await tester.tap(key('qsTime13:00'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1:00 PM – 3:00 PM'), findsOneWidget);
    expect(find.text('2 hours of cleaning'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Longer booking: the end follows, the time stays while it is free.
    await tester.runAsync(() => tester.tap(_hourChips.at(1)));
    await answer(tester);
    expect(find.text('1:00 PM – 4:00 PM'), findsOneWidget);
    expect(slotRequests.last, contains('hours'));

    // The time is taken for more cleaners: it is no longer chosen.
    freeTimes = ['08:00'];
    await tester.runAsync(() => tester.tap(find.byIcon(Icons.add_rounded)));
    await answer(tester);
    expect(find.text('Service time'), findsNothing);
    expect(key('qsTime08:00'), findsOneWidget);
  });

  testWidgets('a later date is picked in the calendar', (tester) async {
    await pump(tester, 360, 'en');
    freeTimes = [];
    // In real time from the start, like the request it leads to.
    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.calendar_today_rounded));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);
      if (_pictureFolder.isNotEmpty) {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(
              find.byKey(const Key('picture')),
            )
            .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$_pictureFolder/qs_calendar.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
      }
      // Next month: only up to the last day that can be booked (2 January).
      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(QsCalendarSheet),
          matching: find.text('3'),
        ),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('January 2027'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      // The weeks up to 19 December are over: not shown.
      expect(find.text('19'), findsNothing);
      await tester.tap(find.text('31'));
      await tester.pump();
    });
    await answer(tester);
    expect(find.byType(QsCalendarSheet), findsNothing);
    expect(find.text('Thu, 31/12/2026'), findsOneWidget);
    expect(key('qsDay5'), findsOneWidget);
    expect(slotRequests.last, contains('2026-12-31'));
    expect(find.textContaining('No start times are available'), findsOneWidget);
  });

  testWidgets('the bill shows VAT, fees and the full total', (tester) async {
    quote = {
      'rate': 25,
      'subtotal': 50,
      'tax_amount': 3,
      'tax_percentage': 5,
      'fees_total': 11,
      'fees': [
        {'title': 'Platform fee', 'amount': 11},
      ],
      'total': 64,
    };
    await pump(tester, 360, 'en');
    // The button has the same total as the bill.
    expect(find.text('Continue · AED 64'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Bill Details'), findsOneWidget);
    expect(find.text('VAT (5%)'), findsOneWidget);
    expect(find.text('Platform fee'), findsOneWidget);
    expect(find.text('+ AED 11'), findsOneWidget);
    expect(find.text('AED 64'), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (_pictureFolder.isNotEmpty) {
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(
              find.byKey(const Key('picture')),
            )
            .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$_pictureFolder/qs_bill.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
      });
    }
  });

  testWidgets('without the server price the bill says so', (tester) async {
    await pump(tester, 360, 'en');
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Any VAT and fees'), findsOneWidget);
    expect(find.text('Total (excl. VAT)'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('an older server still lets customers choose', (tester) async {
    slotsDown = true;
    await pump(tester, 360, 'en');
    // 10:00 now + 30 minutes.
    expect(key('qsTime10:30'), findsOneWidget);
    expect(key('qsTime10:00'), findsNothing);
  });
}
