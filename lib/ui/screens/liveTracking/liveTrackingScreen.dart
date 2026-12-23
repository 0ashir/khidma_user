import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../app/generalImports.dart';

class LiveTrackingScreen extends StatefulWidget {
  const LiveTrackingScreen({
    super.key,
    required this.orderId,
    this.orderLat,
    this.orderLng,
  });

  final String orderId;
  final double? orderLat;
  final double? orderLng;

  static Route route(RouteSettings settings) {
    final args = settings.arguments as Map;
    final String orderId = args['orderId'] as String;
    final double? orderLat = args['orderLat'] as double?;
    final double? orderLng = args['orderLng'] as double?;

    return CupertinoPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => GetLiveTrackingDataCubit(),
        child: LiveTrackingScreen(
          orderId: orderId,
          orderLat: orderLat,
          orderLng: orderLng,
        ),
      ),
    );
  }

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen>
    with TickerProviderStateMixin {
  /// Google Maps-like motion: glitches dropped, car slides, line only ahead.
  final LiveJumpFilter _jump = LiveJumpFilter();
  final LiveRouteProgress _progress = LiveRouteProgress();
  late final LiveMarkerMotion _motion = LiveMarkerMotion(
    vsync: this,
    onFrame: (AppLatLng car) {
      final LiveTrackingDataModel? data = _lastData;
      if (mounted && data != null) _draw(data, car);
    },
  );

  AppMapController? _mapController;
  List<AppMapMarker> _markers = [];
  List<AppMapPolyline> _polylines = [];
  GetLiveTrackingDataCubit? _cubit;
  bool _iconsLoaded = false;
  bool _framed = false;

  BitmapDescriptor? _providerIcon;
  BitmapDescriptor? _orderIcon;

  bool get _hasOrderPosition =>
      widget.orderLat != null && widget.orderLng != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iconsLoaded) {
      _iconsLoaded = true;
      _loadMarkerIcons();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cubit = context.read<GetLiveTrackingDataCubit>();
      _cubit!.startPolling(orderId: widget.orderId);
      _cubit!.onTransientError = () {
        if (!context.mounted) return;
        UiUtils.showMessage(
          context,
          'locationUpdateFailed'.translate(context: context),
          ToastificationType.warning,
        );
      };
    });
  }

  static const double _techSize = 56;
  static const double _destSize = 44;
  LiveTrackingDataModel? _lastData;

  Future<void> _loadMarkerIcons() async {
    final Color accent = context.colors.textBrand;
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final results = await Future.wait([
      LiveMapStyle.destinationIcon(
        accent: accent,
        size: _destSize,
        pixelRatio: ratio,
      ),
      LiveMapStyle.technicianIcon(
        accent: accent,
        size: _techSize,
        pixelRatio: ratio,
      ),
    ]);
    if (!mounted) return;
    setState(() {
      _orderIcon = results[0];
      _providerIcon = results[1];
    });
    // Markers built before the icons were ready: redraw them.
    if (_lastData != null) _updateMap(_lastData!);
  }

  @override
  void dispose() {
    _cubit?.onTransientError = null;
    _cubit?.stopPolling();
    _motion.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  /// New data (real-time position or poll): ignore GPS glitches, glide the
  /// car to the new position and redraw route / ETA where the car is shown.
  void _updateMap(LiveTrackingDataModel data) {
    _lastData = data;
    final AppLatLng target = AppLatLng(data.latitude, data.longitude);
    if (_jump.accept(target)) _motion.moveTo(target);
    final AppLatLng? shown = _motion.position;
    if (shown != null) _draw(data, shown);
  }

  void _draw(LiveTrackingDataModel data, AppLatLng providerPos) {
    if (_hasOrderPosition) {
      final orderPos = AppLatLng(widget.orderLat!, widget.orderLng!);
      final bool hasRouteLine = data.routePoints.length >= 2;
      final List<AppLatLng> routeLine = hasRouteLine
          ? (_progress..setRoute(data.routePoints)).ahead(providerPos)
          : [providerPos, orderPos];
      // Like Google Maps: draw the car on the road, not beside it.
      final AppLatLng carOnMap = hasRouteLine
          ? (_progress.snappedCar ?? providerPos)
          : providerPos;
      final markers = [
        AppMapMarker(
          id: 'order_location',
          position: orderPos,
          googleIcon:
              _orderIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
          osmChild: LiveMapStyle.destinationWidget(
            context.colors.textBrand,
            _destSize,
          ),
          infoWindowTitle: 'serviceLocation'.translate(context: context),
        ),
        AppMapMarker(
          id: 'provider_location',
          position: carOnMap,
          anchor: const Offset(0.5, 0.5),
          googleIcon:
              _providerIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          osmChild: LiveMapStyle.technicianWidget(
            context.colors.textBrand,
            _techSize,
          ),
          infoWindowTitle: 'providerLocation'.translate(context: context),
        ),
      ];

      final polylines = LiveMapStyle.route(
        id: 'tracking_line',
        points: routeLine,
        accent: context.colors.textBrand,
      );

      // Frame both points once; later real-time moves keep the user's zoom.
      if (!_framed && _mapController != null) {
        _framed = true;
        _mapController!.fitBounds(providerPos, orderPos);
      }

      setState(() {
        _markers = markers;
        _polylines = polylines;
      });
    } else {
      setState(() {
        _markers = [
          AppMapMarker(
            id: 'provider_location',
            position: providerPos,
            anchor: const Offset(0.5, 0.5),
            googleIcon:
                _providerIcon ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueOrange,
                ),
            osmChild: LiveMapStyle.technicianWidget(
              context.colors.textBrand,
              _techSize,
            ),
            infoWindowTitle: 'providerLocation'.translate(context: context),
          ),
        ];
        _polylines = [];
      });
      if (!_framed && _mapController != null) {
        _framed = true;
        _mapController!.animateTo(providerPos, zoom: 14);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: UiUtils.getSystemUiOverlayStyle(context: context),
      child: Scaffold(
        backgroundColor: context.colors.backgroundSecondary,
        appBar: UiUtils.getSimpleAppBar(
          context: context,
          title: 'liveTracking'.translate(context: context),
        ),
        body: Hero(
          tag: 'live-tracking-map-${widget.orderId}',
          flightShuttleBuilder: (_, animation, direction, fromCtx, __) =>
              AnimatedBuilder(
                animation: animation,
                builder: (ctx, _) => Container(
                  decoration: BoxDecoration(
                    color: fromCtx.colors.surfaceElevated,
                    borderRadius: BorderRadius.lerp(
                      BorderRadius.circular(12),
                      BorderRadius.zero,
                      direction == HeroFlightDirection.push
                          ? animation.value
                          : 1 - animation.value,
                    ),
                  ),
                ),
              ),
          child: _buildMap(),
        ),
      ),
    );
  }

  Widget _buildMap() {
    return BlocConsumer<GetLiveTrackingDataCubit, GetLiveTrackingDataState>(
      listener: (context, state) {
        if (state is GetLiveTrackingDataSuccess) {
          _updateMap(state.data);
        }
      },
      builder: (context, state) {
        if (state is GetLiveTrackingDataFailure) {
          return Center(
            child: ErrorContainer(
              errorMessage: state.errorMessage.translate(context: context),
              onTapRetry: () => context
                  .read<GetLiveTrackingDataCubit>()
                  .startPolling(orderId: widget.orderId),
            ),
          );
        }

        final LiveTrackingDataModel? data = state is GetLiveTrackingDataSuccess
            ? state.data
            : null;

        final initialCenter = data != null
            ? AppLatLng(data.latitude, data.longitude)
            : _hasOrderPosition
            ? AppLatLng(widget.orderLat!, widget.orderLng!)
            : const AppLatLng(0, 0);
        final initialZoom = data != null || _hasOrderPosition ? 14.0 : 2.0;

        return Stack(
          children: [
            AppMapView(
              initialCenter: initialCenter,
              initialZoom: initialZoom,
              markers: _markers,
              polylines: _polylines,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
              onMapReady: (controller) {
                _mapController = controller;
                if (data != null) _updateMap(data);
              },
            ),
            if (state is GetLiveTrackingDataLoading)
              const Center(child: CircularProgressIndicator()),
            if (data != null)
              PositionedDirectional(
                top: 12,
                start: 12,
                end: 12,
                child: LiveTrackingEtaBanner(data: data, showShareSwitch: true),
              ),
          ],
        );
      },
    );
  }
}
