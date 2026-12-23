import 'dart:io';
import 'dart:ui' as ui;

import 'package:e_demand/app/generalImports.dart' hide File, Platform;
import 'package:e_demand/ui/screens/category/widgets/categoryProviderCard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// --dart-define=TAGS_PNG=<folder> also saves a picture of the cards.
const String _pictureFolder = String.fromEnvironment('TAGS_PNG');

/// Tests have no network: font downloads just never finish.
class _NoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(final SecurityContext? context) => _NoClient();
}

class _NoClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Future<HttpClientRequest> openUrl(final String method, final Uri url) =>
      Completer<HttpClientRequest>().future;
  @override
  Future<HttpClientRequest> getUrl(final Uri url) => openUrl('GET', url);
  @override
  void close({final bool force = false}) {}
}

class _Settings extends SystemSettingCubit {
  _Settings() : super(settingRepository: SettingRepository());
  @override
  String get systemDistanceUnit => 'km';
  @override
  String get systemCurrency => 'AED ';
  @override
  String get systemCurrencyCountryCode => 'AED';
  @override
  String get systemDecimalPoints => '2';
}

final String _today = DateTime.now().toIso8601String().substring(0, 10);

Widget _card(final String name, final String mode, final Map availability) =>
    CategoryProviderCard(
      provider: Providers.fromJson({
        'id': 1,
        'company_name': name,
        'average_rating': 4.8,
        'number_of_ratings': 987,
        'total_services': 7,
        'distance': 27.3,
        'starting_price': 140,
        'booking_mode': mode,
        'availability': availability,
      }),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = _NoNetwork();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) => Completer<Object?>().future,
        );
    Hive.init(Directory.systemTemp.createTempSync('tags').path);
    for (final box in [
      HiveRepository.authStatusBoxKey,
      HiveRepository.themeBoxKey,
      HiveRepository.userDetailBoxKey,
      HiveRepository.languageBoxKey,
      HiveRepository.placesBoxKey,
    ]) {
      await Hive.openBox(box);
    }
  });

  test('busy providers come before closed ones, each once', () {
    Providers p(
      final int id,
      final String status,
      final String time,
      final double rating,
    ) => Providers.fromJson({
      'id': id,
      'average_rating': rating,
      'booking_mode': 'next_available',
      'availability': {
        'slot_date': _today,
        'slot_time': time,
        'status': status,
      },
    });
    final list = [
      p(1, 'closed', '08:00:00', 5),
      p(2, 'busy', '20:00:00', 4.9),
      p(3, 'busy', '18:00:00', 4.1),
      p(2, 'busy', '20:00:00', 4.9),
    ];
    List<String?> ids(final String? sortBy) => sortUnavailableProviders(
      list,
      sortBy: sortBy,
    ).map((final e) => e.providerId ?? e.id).toList();
    expect(ids(null), ['3', '2', '1']);
    expect(ids('highly_rated'), ['2', '3', '1']);
  });

  for (final double width in [320, 360]) {
    testWidgets('each provider shows its own tag at $width', (tester) async {
      await tester.runAsync(() async {
        await AppLocalization.preloadBundled();
        if (_pictureFolder.isEmpty) return;
        final outfit = File(
          'store_screenshots/source/fonts/Outfit-Variable.ttf',
        ).readAsBytesSync();
        for (final w in ['regular', '500', '600', '700']) {
          await (FontLoader(
            'Outfit_$w',
          )..addFont(Future.value(ByteData.view(outfit.buffer)))).load();
        }
      });
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = Size(width * 2, 1700);
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<SystemSettingCubit>(create: (_) => _Settings()),
            BlocProvider<CountrySettingsCubit>(
              create: (_) => CountrySettingsCubit(SettingRepository()),
            ),
            BlocProvider<BookmarkCubit>(
              create: (_) => BookmarkCubit(BookmarkRepository()),
            ),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: buildKigenTheme(Brightness.light),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: const [
                AppLocalization.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _card('Amjad car wash', 'scheduled', {
                      'slot_date': _today,
                      'slot_time': '18:00:00',
                    }),
                    _card('Famous Cleaning Services', 'instant', {
                      'mode': 'doorstep',
                      'eta_min': 20,
                      'eta_max': 30,
                    }),
                    _card(
                      'Master Green Facility Management',
                      'next_available',
                      {
                        'slot_date': _today,
                        'slot_time': '11:00:00',
                        'status': 'busy',
                      },
                    ),
                    _card('Clean Care Services', 'next_available', {
                      'slot_date': _today,
                      'slot_time': '10:00:00',
                      'status': 'closed',
                      'opens_date': _today,
                      'opens_time': '09:00:00',
                    }),
                    _card('Older server', 'next_available', {
                      'slot_date': _today,
                      'slot_time': '12:00:00',
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // Image / plugin loading is not available in tests; layout errors are.
      Object? error;
      while ((error = tester.takeException()) != null) {
        expect(error.toString(), isNot(contains('overflowed')));
      }

      expect(find.text('Available'), findsNWidgets(2));
      expect(find.text('Busy'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.textContaining('Next available: '), findsNWidgets(2));
      expect(find.textContaining('Opens at '), findsOneWidget);
      expect(find.text('Book Now'), findsNWidgets(2));
      expect(find.textContaining('Arrives in'), findsNothing);
      expect(find.text('Schedule Now'), findsNWidgets(3));

      if (_pictureFolder.isNotEmpty) {
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$_pictureFolder/tags_${width.toInt()}.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
    });
  }
}
