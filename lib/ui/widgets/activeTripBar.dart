import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/material.dart';

/// Opens the booking details of [bookingId] and, when its technician is on
/// the way and sharing their position, the live map on top of them. Used by the
/// "on the way" bar and by booking notifications, so the customer lands
/// straight on the map the way ride-hailing and delivery apps do.
Future<void> openLiveTrackingOrDetails(final String bookingId) async {
  final NavigatorState? navigator = UiUtils.rootNavigatorKey.currentState;
  if (navigator == null || bookingId.isEmpty) return;

  // Details open at once (with their shimmer); the map is laid on top when
  // the booking turns out to be trackable, so Back returns to the booking.
  unawaited(
    navigator.pushNamed(bookingDetails, arguments: {'bookingId': bookingId}),
  );

  try {
    final BookingDetailModel booking = await BookingRepository()
        .fetchBookingDetails(id: bookingId)
        .timeout(const Duration(seconds: 8));
    final bool trackable =
        booking.status == 'on_the_way' &&
        booking.bookingType != 'at_store' &&
        (booking.liveTrackingStarted ?? false);
    if (!trackable) return;

    // The tracking screen needs the service address position for the pin
    // and the route line.
    double? orderLat;
    double? orderLng;
    final BuildContext context = navigator.context;
    if (context.mounted) {
      final GetAddressCubit addresses = context.read<GetAddressCubit>();
      if (addresses.state is! GetAddressSuccess) await addresses.fetchAddress();
      final GetAddressState state = addresses.state;
      if (state is GetAddressSuccess) {
        for (final GetAddressModel a in state.data) {
          if (a.id == booking.addressId) {
            orderLat = double.tryParse(a.lattitude ?? '');
            orderLng = double.tryParse(a.longitude ?? '');
            break;
          }
        }
      }
    }

    await navigator.pushNamed(
      liveTrackingRoute,
      arguments: {
        'orderId': bookingId,
        'orderLat': orderLat,
        'orderLng': orderLng,
      },
    );
  } catch (_) {
    // Booking details are already open.
  }
}

/// Keeps the customer's booking whose technician is on the way, if any.
/// Refreshed on launch, when the app comes back to the foreground and on
/// booking status pushes; polled slowly while a trip is showing so the bar
/// goes away once the technician arrives.
class ActiveTripController {
  ActiveTripController._();

  static final ActiveTripController instance = ActiveTripController._();

  final ValueNotifier<BookingListItem?> trip = ValueNotifier(null);
  Timer? _poll;
  bool _loading = false;

  Future<void> refresh() async {
    if (_loading) return;
    if (HiveRepository.getUserToken.isEmpty) {
      _set(null);
      return;
    }
    _loading = true;
    try {
      final BookingBuckets buckets = await BookingRepository()
          .fetchAllBookings();
      final BookingListItem? onTheWay = (buckets.ongoingBookings ?? const [])
          .where((final b) => b.status == 'on_the_way')
          .firstOrNull;
      _set(onTheWay);
    } catch (_) {
      // Keep what is shown; the next refresh tries again.
    } finally {
      _loading = false;
    }
  }

  void _set(final BookingListItem? value) {
    trip.value = value;
    _poll?.cancel();
    _poll = value == null
        ? null
        : Timer.periodic(const Duration(seconds: 60), (_) => refresh());
  }

  void clear() => _set(null);
}

/// Whether the Home tab shows its cart bar on top of the bottom navigation.
/// Then Home draws the trip bar above the cart bar; otherwise the bottom
/// navigation draws it (the two never overlap).
bool homeCartBarShowing(final CartState cartState) =>
    cartState is CartFetchSuccess &&
    (int.tryParse(cartState.cartData.totalQuantity ?? '0') ?? 0) != 0 &&
    (cartState.cartData.cartDetails?.isNotEmpty ?? false);

/// Sticky "Technician on the way · Track" bar shown above the bottom
/// navigation on every tab while a technician is driving to the customer.
class ActiveTripBar extends StatelessWidget {
  const ActiveTripBar({super.key});

  @override
  Widget build(final BuildContext context) =>
      ValueListenableBuilder<BookingListItem?>(
        valueListenable: ActiveTripController.instance.trip,
        builder: (final context, final trip, _) {
          if (trip == null || (trip.id ?? '').isEmpty) {
            return const SizedBox.shrink();
          }
          final String provider = trip.provider?.companyName ?? '';
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Material(
              color: context.colors.backgroundBrand,
              borderRadius: BorderRadius.circular(12),
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => openLiveTrackingOrDetails(trip.id!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.directions_car_rounded,
                        color: context.colors.textInverseLight,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CustomText(
                              trOr(
                                context,
                                'technicianOnTheWay',
                                'Your technician is on the way',
                              ),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.colors.textInverseLight,
                              maxLines: 1,
                            ),
                            if (provider.isNotEmpty)
                              CustomText(
                                provider,
                                fontSize: 12,
                                color: context.colors.textInverseLight,
                                maxLines: 1,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CustomText(
                        trOr(context, 'trackOrder', 'Track Order'),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.colors.textInverseLight,
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: context.colors.textInverseLight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
}
