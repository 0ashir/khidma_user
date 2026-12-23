import 'package:flutter/material.dart';

import '../../app/generalImports.dart';

class MiniMapWidget extends StatefulWidget {
  const MiniMapWidget({
    super.key,
    required this.orderId,
    required this.handymanLat,
    required this.handymanLng,
    this.orderLat,
    this.orderLng,
    this.routePoints = const [],
  });

  final String orderId;
  final double handymanLat;
  final double handymanLng;
  final double? orderLat;
  final double? orderLng;

  /// Road route from the server ([lat, lng] pairs); straight line until it arrives.
  final List<List<double>> routePoints;

  @override
  State<MiniMapWidget> createState() => _MiniMapWidgetState();
}

class _MiniMapWidgetState extends State<MiniMapWidget> {
  /// Glitch-free car position and forward-only route (like the full map).
  final LiveJumpFilter _jump = LiveJumpFilter();
  final LiveRouteProgress _progress = LiveRouteProgress();
  late AppLatLng _car = AppLatLng(widget.handymanLat, widget.handymanLng);
  bool _carSeeded = false;

  AppLatLng _filteredCar() {
    final AppLatLng next = AppLatLng(widget.handymanLat, widget.handymanLng);
    if (!_carSeeded) {
      _carSeeded = true;
      _jump.accept(next);
      return _car = next;
    }
    if (next.latitude != _car.latitude || next.longitude != _car.longitude) {
      if (_jump.accept(next)) _car = next;
    }
    return _car;
  }

  BitmapDescriptor? _handymanIcon;
  BitmapDescriptor? _orderIcon;
  bool _iconsLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iconsLoaded) {
      _iconsLoaded = true;
      _loadIcons();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  static const double _techSize = 40;
  static const double _destSize = 34;

  Future<void> _loadIcons() async {
    final Color accent = context.colors.textBrand;
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final results = await Future.wait([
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
      _handymanIcon = results[0];
      _orderIcon = results[1];
    });
  }

  static Widget _flightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          color: fromHeroContext.colors.surfaceElevated,
          borderRadius: BorderRadius.lerp(
            BorderRadius.circular(12),
            BorderRadius.zero,
            direction == HeroFlightDirection.push
                ? animation.value
                : 1 - animation.value,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final handymanPos = _filteredCar();
    final hasOrder = widget.orderLat != null && widget.orderLng != null;
    final orderPos = hasOrder
        ? AppLatLng(widget.orderLat!, widget.orderLng!)
        : null;

    final initialCenter = hasOrder
        ? AppLatLng(
            (handymanPos.latitude + orderPos!.latitude) / 2,
            (handymanPos.longitude + orderPos.longitude) / 2,
          )
        : handymanPos;
    final initialZoom = hasOrder ? 12.0 : 14.0;

    final List<List<double>> route = widget.routePoints;
    final bool hasRouteLine = orderPos != null && route.length >= 2;
    final List<AppLatLng> routeLine = hasRouteLine
        ? (_progress..setRoute(route)).ahead(handymanPos)
        : const [];
    final polylines = orderPos == null
        ? <AppMapPolyline>[]
        : LiveMapStyle.route(
            id: 'mini_track',
            points: hasRouteLine ? routeLine : [handymanPos, orderPos],
            accent: context.colors.textBrand,
            compact: true,
          );
    // Like Google Maps: draw the car on the road, not beside it.
    final AppLatLng carOnMap = hasRouteLine
        ? (_progress.snappedCar ?? handymanPos)
        : handymanPos;

    final markers = [
      AppMapMarker(
        id: 'mini_handyman',
        position: carOnMap,
        anchor: const Offset(0.5, 0.5),
        googleIcon:
            _handymanIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        osmChild: LiveMapStyle.technicianWidget(
          context.colors.textBrand,
          _techSize,
        ),
      ),
      if (orderPos != null)
        AppMapMarker(
          id: 'mini_order',
          position: orderPos,
          googleIcon:
              _orderIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          osmChild: LiveMapStyle.destinationWidget(
            context.colors.textBrand,
            _destSize,
          ),
        ),
    ];

    return Hero(
      tag: 'live-tracking-map-${widget.orderId}',
      flightShuttleBuilder: _flightShuttle,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 180,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: AppMapView(
                    liteMode: true,
                    initialCenter: initialCenter,
                    initialZoom: initialZoom,
                    markers: markers,
                    polylines: polylines,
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
                  onTap: () => Navigator.pushNamed(
                    context,
                    liveTrackingRoute,
                    arguments: {
                      'orderId': widget.orderId,
                      'orderLat': widget.orderLat,
                      'orderLng': widget.orderLng,
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
