import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/checkout/widgets/checkoutVehiclesCard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> item(
  final String id, {
  required final int qty,
  required final bool car,
  final List<Map<String, dynamic>> addons = const [],
  final Map<int, List<dynamic>> ticked = const {},
}) => {
  'service_id': id,
  'service_title': 'Service $id',
  'qty': '$qty',
  'requires_car_plate': car,
  'available_addons': addons,
  'units': [
    for (int i = 1; i <= qty; i++)
      {'unit_no': i, 'addon_ids': ticked[i] ?? <dynamic>[]},
  ],
};

Cart cart(final List<Map<String, dynamic>> items) => Cart.fromJson({
  'cart_id': '1',
  'provider_id': '10',
  'services_total': 147.5,
  'addons_total': '35',
  'items': items,
});

/// Answers each save only when the test says so.
class FakeCartRepository extends CartRepository {
  final List<(Set<int>, Completer<Cart>)> calls = [];

  @override
  Future<Cart> setCartAddons({
    required final String providerId,
    required final String serviceId,
    required final int unitNo,
    required final Set<int> addonIds,
  }) {
    calls.add((addonIds, Completer<Cart>()));
    return calls.last.$2.future;
  }

  @override
  Future<Map<String, dynamic>> getUserCart({
    required final bool useAuthToken,
    final String? reOrderId,
    final String? cartId,
  }) async => throw ApiException('offline');
}

void main() {
  late Directory storage;
  final Map<String, dynamic> wax = {
    'id': '5',
    'name': 'Wax',
    'price': '15',
    'extra_minutes': '10',
  };
  final Map<String, dynamic> shine = {
    'id': 6,
    'name': 'Tyre Shine',
    'price': 20,
    'extra_minutes': 0,
  };

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = await Directory.systemTemp.createTemp('addons-test');
    Hive.init(storage.path);
    await Hive.openBox(HiveRepository.languageBoxKey);
    await Hive.openBox(HiveRepository.userDetailBoxKey);
  });

  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  final Cart full = cart([
    item(
      '2',
      qty: 2,
      car: true,
      addons: [wax, shine],
      ticked: {
        2: ['5', 6],
      },
    ),
    item('3', qty: 1, car: false),
    item('4', qty: 1, car: true),
  ]);

  test('reads the add-ons of each car', () {
    final CartDetails first = full.cartDetails!.first;
    expect(full.servicesTotal, 147.5);
    expect(full.addonsTotal, 35);
    expect(full.addonMinutes, 10);
    expect(first.addonsOf(first.units[0]), isEmpty);
    expect(first.addonsOf(first.units[1]).map((final a) => a.name), [
      'Wax',
      'Tyre Shine',
    ]);
  });

  test('plates follow the cart order and skip services without a car', () {
    expect(CheckoutVehiclesCard.plateKeys(full), ['2-1', '2-2', '4-1']);
  });

  test('an older server without add-ons keeps the old checkout', () {
    final Cart old = Cart.fromJson({
      'cart_id': '1',
      'items': [
        {'service_id': '2', 'service_title': 'Wash', 'qty': '1'},
      ],
    });
    expect(CheckoutVehiclesCard.hasContent(old), isFalse);
    expect(old.addonsTotal, 0);
  });

  test('booked cars carry their plate and add-ons', () {
    final service = BookingDetailsService.fromJson({
      'service_id': '2',
      'units': [
        {
          'unit_no': 1,
          'car_plate_number': 'A 123',
          'addons': [wax, shine],
        },
        {'unit_no': 2, 'car_plate_number': 'B 9', 'addons': <dynamic>[]},
      ],
    });
    expect(service.units.map((final u) => u.plate), ['A 123', 'B 9']);
    expect(service.addonsTotal, 35);
  });

  group('picking add-ons', () {
    late FakeCartRepository repository;
    late CartCubit cubit;
    final List<Object> errors = [];

    Cart priced() => Cart.fromJson({
      'cart_id': '1',
      'provider_id': '10',
      'sub_total': 105,
      'sub_total_without_tax': 100,
      'tax_value': 6,
      'overall_amount': 126,
      'final_total': 116,
      'services_total': 105,
      'addons_total': 0,
      'tax_breakdown': {
        'services': {'base_amount': 100, 'total_tax': 5, 'total_with_tax': 105},
      },
      'items': [
        item('2', qty: 1, car: true, addons: [wax, shine]),
      ],
    });
    Cart shown() => (cubit.state as CartFetchSuccess).cartData;
    void pick(final Set<int> ids) {
      final CartDetails line = shown().cartDetails!.first;
      cubit.setUnitAddons(line, line.units.first, ids, onError: errors.add);
    }

    setUp(() {
      errors.clear();
      repository = FakeCartRepository();
      cubit = CartCubit(repository)..updateCartDetails(priced());
    });
    tearDown(() => cubit.close());

    test('the bill follows at once and the server has the last word', () async {
      pick({5});
      pick({5, 6});
      expect(shown().addonsTotal, 35);
      expect(shown().servicesTotal, 105);
      expect(shown().subTotal, '140.00');
      expect(shown().overallAmount, '161.00');
      expect(shown().finalTotal, '151.00');
      expect(
        shown().taxBreakdown!.groups['services']!.totalWithTax,
        closeTo(140, 0.001),
      );
      expect(cubit.isSavingAddons, isTrue);
      await pumpEventQueue();
      // Quick ticks are stored together.
      expect(repository.calls.single.$1, {5, 6});
      pick({6});
      repository.calls[0].$2.complete(priced());
      await pumpEventQueue();
      // An answer to an older pick does not undo the newer one.
      expect(shown().addonsTotal, 20);
      expect(repository.calls.last.$1, {6});
      final Cart answer = priced()..overallAmount = '146.5';
      repository.calls.last.$2.complete(answer);
      expect(await cubit.addonsSaved, isTrue);
      expect(shown().overallAmount, '146.5');
      expect(cubit.isSavingAddons, isFalse);
    });

    test('a percentage fee moves with the add-ons, as on the live server', () {
      final Cart live = Cart.fromJson({
        'sub_total': 1600,
        'sub_total_without_tax': 1600,
        'overall_amount': 1680,
        'final_total': 1680,
        'fees': [
          {'id': 1, 'value_type': 'percentage', 'value': '5.00', 'amount': 80},
        ],
        'items': [
          item('2', qty: 1, car: true, addons: [wax, shine]),
        ],
      });
      final CartDetails line = live.cartDetails!.first;
      live.applyUnitAddons(line, line.units.first, {5, 6});
      expect(live.fees!.single.amount, '82');
      expect(live.payableAmount(atStore: false), 1717);
      live.applyUnitAddons(line, line.units.first, {});
      expect(live.payableAmount(atStore: false), 1680);
    });

    test('a failed save puts the old picks and totals back', () async {
      pick({5});
      await pumpEventQueue();
      final Future<bool> saved = cubit.addonsSaved;
      repository.calls.single.$2.completeError(ApiException('off'));
      expect(await saved, isFalse);
      await pumpEventQueue();
      expect(errors, hasLength(1));
      expect(shown().addonsTotal, 0);
      expect(shown().overallAmount, '126.00');
      expect(shown().cartDetails!.first.units.first.addonIds, isEmpty);
    });
  });

  Future<void> pump(
    final WidgetTester tester, {
    required final bool editable,
  }) async {
    tester.view.physicalSize = const Size(720, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => AppThemeCubit(SettingRepository())),
          BlocProvider(
            create: (_) => CountrySettingsCubit(SettingRepository()),
          ),
          BlocProvider(
            create: (_) =>
                SystemSettingCubit(settingRepository: SettingRepository()),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [KigenColors.light()]),
          localizationsDelegates: const [AppLocalization.delegate],
          home: Scaffold(
            body: SingleChildScrollView(
              child: CheckoutVehiclesCard(
                cart: full,
                editable: editable,
                plateBuilder: (final key) => Text('plate $key'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final TargetPlatformVariant phones = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('add-ons sit under each plate, one car open at a time', (
    tester,
  ) async {
    await pump(tester, editable: true);
    double top(final Finder f) => tester.getTopLeft(f).dy;

    // The first car is open by default and nothing is ticked for it.
    expect(find.text('Wax'), findsOneWidget);
    expect(find.text('+10 min'), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(2));
    expect(find.byIcon(Icons.check_box), findsNothing);
    expect(
      top(find.text('+ Add-ons')),
      greaterThan(top(find.text('plate 2-1'))),
    );
    expect(top(find.text('Wax')), lessThan(top(find.text('plate 2-2'))));
    expect(top(find.text('Add-ons')), greaterThan(top(find.text('plate 2-2'))));
    expect(top(find.text('Add-ons')), lessThan(top(find.text('plate 4-1'))));

    // The closed second car still tells its count and total.
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.textContaining('35'), findsOneWidget);
    // A service without a car and without add-ons is left out.
    expect(find.text('Service 3'), findsNothing);

    // Opening the second car closes the first one.
    await tester.tap(find.text('Add-ons'));
    await tester.pumpAndSettle();
    expect(find.text('Wax'), findsOneWidget);
    expect(top(find.text('Wax')), greaterThan(top(find.text('plate 2-2'))));
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));

    // Its own arrow closes it; all stay closed then.
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up));
    await tester.pumpAndSettle();
    expect(find.text('Wax'), findsNothing);
    expect(find.text('2 selected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: phones);

  testWidgets('picks stay per car while opening and closing', (tester) async {
    final repository = FakeCartRepository();
    final cubit = CartCubit(repository)
      ..updateCartDetails(
        cart([
          item('2', qty: 2, car: true, addons: [wax, shine]),
        ]),
      );
    addTearDown(cubit.close);
    tester.view.physicalSize = const Size(720, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cubit),
          BlocProvider(create: (_) => AppThemeCubit(SettingRepository())),
          BlocProvider(
            create: (_) => CountrySettingsCubit(SettingRepository()),
          ),
          BlocProvider(
            create: (_) =>
                SystemSettingCubit(settingRepository: SettingRepository()),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData(extensions: [KigenColors.light()]),
          localizationsDelegates: const [AppLocalization.delegate],
          home: Scaffold(
            body: BlocBuilder<CartCubit, CartState>(
              builder: (_, final state) => CheckoutVehiclesCard(
                cart: (state as CartFetchSuccess).cartData,
                editable: true,
                plateBuilder: (final key) => Text('plate $key'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    List<Set<int>> ids() => [
      for (final u
          in (cubit.state as CartFetchSuccess)
              .cartData
              .cartDetails!
              .first
              .units)
        u.addonIds,
    ];
    expect(ids(), [<int>{}, <int>{}]);

    await tester.tap(find.text('Wax'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    // Open the second car and pick something else there.
    await tester.tap(find.text('+ Add-ons'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box), findsNothing);
    await tester.tap(find.text('Tyre Shine'));
    await tester.pumpAndSettle();
    expect(ids(), [
      {5},
      {6},
    ]);
    expect(find.text('1 selected'), findsNWidgets(2));
    // Back to the first car: its pick is still there and can be removed.
    await tester.tap(find.text('Add-ons').first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    await tester.tap(find.text('Wax'));
    await tester.pumpAndSettle();
    expect(ids(), [
      <int>{},
      {6},
    ]);
    expect(tester.takeException(), isNull);
  }, variant: phones);

  testWidgets('a reorder only shows what was booked', (tester) async {
    await pump(tester, editable: false);
    expect(find.text('+ Add-ons'), findsNothing);
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));
    await tester.tap(find.text('Wax'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
