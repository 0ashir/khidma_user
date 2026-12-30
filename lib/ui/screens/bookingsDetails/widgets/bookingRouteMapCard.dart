import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/ui/screens/bookingsDetails/widgets/bookingDetailSection.dart';
import 'package:flutter/material.dart';

/// Small map at the top of Booking Details: the provider and the service
/// address, joined by a line. Shown only when the provider has a location.
class BookingRouteMapCard extends StatefulWidget {
  const BookingRouteMapCard({super.key, required this.booking});

  final BookingDetailModel booking;

  static bool canShow(final BookingDetailModel booking) =>
      double.tryParse(booking.provider?.latitude ?? '') != null &&
      double.tryParse(booking.provider?.longitude ?? '') != null;

  @override
  State<BookingRouteMapCard> createState() => _BookingRouteMapCardState();
}

class _BookingRouteMapCardState extends State<BookingRouteMapCard> {
  static const double _techSize = 36;
  static const double _destSize = 32;

  AppLatLng? _address;
  BitmapDescriptor? _providerIcon;
  BitmapDescriptor? _addressIcon;
  bool _started = false;

  bool get _isAtStore => widget.booking.bookingType == 'at_store';

  AppLatLng get _provider => AppLatLng(
    double.parse(widget.booking.provider!.latitude!),
    double.parse(widget.booking.provider!.longitude!),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _loadIcons();
    if (!_isAtStore) _findAddress();
  }

  Future<void> _loadIcons() async {
    final Color accent = context.colors.textBrand;
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final icons = await Future.wait([
      LiveMapStyle.technicianIcon(
        accent: accent,
        size: _techSize,
        pixelRatio: ratio,
      ),
      LiveMapStyle.destinationIcon(
        accent: accent,
        size: _destSize,
        pixelRatio: ratio,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _providerIcon = icons[0];
      _addressIcon = icons[1];
    });
  }

  Future<void> _findAddress() async {
    final String id = widget.booking.addressId ?? '';
    if (id.isEmpty) return;
    try {
      final GetAddressCubit cubit = context.read<GetAddressCubit>();
      if (cubit.state is! GetAddressSuccess) await cubit.fetchAddress();
      final state = cubit.state;
      if (state is! GetAddressSuccess) return;
      for (final address in state.data) {
        if (address.id != id) continue;
        final double? lat = double.tryParse(address.lattitude ?? '');
        final double? lng = double.tryParse(address.longitude ?? '');
        if (lat != null && lng != null && mounted) {
          setState(() => _address = AppLatLng(lat, lng));
        }
        return;
      }
    } catch (_) {}
  }

  void _openDirections() {
    final AppLatLng target = _isAtStore || _address == null
        ? _provider
        : _address!;
    UiUtils.openMap(
      context,
      latitude: target.latitude.toString(),
      longitude: target.longitude.toString(),
    );
  }

  /// Zoom that keeps both points in view on a ~350 px wide map.
  double _zoomFor(final AppLatLng a, final AppLatLng b) {
    final double span = [
      (a.latitude - b.latitude).abs(),
      (a.longitude - b.longitude).abs(),
    ].reduce((x, y) => x > y ? x : y);
    if (span < 0.005) return 15;
    if (span < 0.01) return 14;
    if (span < 0.03) return 13;
    if (span < 0.06) return 12;
    if (span < 0.12) return 11;
    if (span < 0.25) return 10;
    if (span < 0.5) return 9;
    return 8;
  }

  @override
  Widget build(final BuildContext context) {
    final AppLatLng provider = _provider;
    final AppLatLng? address = _address;
    final AppLatLng center = address == null
        ? provider
        : AppLatLng(
            (provider.latitude + address.latitude) / 2,
            (provider.longitude + address.longitude) / 2,
          );
    final Color accent = context.colors.textBrand;

    return BdCard(
      child: SizedBox(
        height: 170,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AppMapView(
                  key: ValueKey('bd-map-${address != null}'),
                  liteMode: true,
                  initialCenter: center,
                  initialZoom: address == null
                      ? 14
                      : _zoomFor(provider, address),
                  markers: [
                    AppMapMarker(
                      id: 'bd_provider',
                      position: provider,
                      anchor: const Offset(0.5, 0.5),
                      googleIcon:
                          _providerIcon ??
                          BitmapDescriptor.defaultMarkerWithHue(
                            BitmapDescriptor.hueViolet,
                          ),
                      osmChild: LiveMapStyle.technicianWidget(
                        accent,
                        _techSize,
                      ),
                    ),
                    if (address != null)
                      AppMapMarker(
                        id: 'bd_address',
                        position: address,
                        googleIcon:
                            _addressIcon ??
                            BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueBlue,
                            ),
                        osmChild: LiveMapStyle.destinationWidget(
                          accent,
                          _destSize,
                        ),
                      ),
                  ],
                  polylines: address == null
                      ? const []
                      : LiveMapStyle.route(
                          id: 'bd_route',
                          points: [provider, address],
                          accent: accent,
                          compact: true,
                        ),
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  scrollGesturesEnabled: false,
                  zoomGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  rotateGesturesEnabled: false,
                ),
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openDirections,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
