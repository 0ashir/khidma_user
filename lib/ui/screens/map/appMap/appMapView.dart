import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart' as fmap;
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as osm;

import '../../../../cubits/systemSettingCubit.dart';
import 'appMapController.dart';
import 'appMapTypes.dart';

/// Renders either a Google Map or an OpenStreetMap tile map depending on
/// [SystemSettingCubit.isOpenStreetMap], behind one shared, provider-agnostic API.
///
/// Known limitations vs. the Google path: no dark-tile theming for OSM (always
/// renders the standard light OSM raster tiles), and no custom animated tap
/// tooltip (that behaviour is specific to the `custom_info_window` package).
class AppMapView extends StatefulWidget {
  const AppMapView({
    super.key,
    required this.initialCenter,
    this.initialZoom = 16,
    this.markers = const [],
    this.polylines = const [],
    this.onTap,
    this.onCameraMove,
    this.onCameraMoveStarted,
    this.onCameraIdle,
    this.onMapReady,
    this.zoomControlsEnabled = true,
    this.scrollGesturesEnabled = true,
    this.zoomGesturesEnabled = true,
    this.tiltGesturesEnabled = true,
    this.rotateGesturesEnabled = true,
    this.myLocationButtonEnabled = false,
    this.liteMode = false,
    this.googleMapStyle,
    this.showOsmAttribution = true,
  });

  final AppLatLng initialCenter;
  final double initialZoom;
  final List<AppMapMarker> markers;
  final List<AppMapPolyline> polylines;
  final void Function(double latitude, double longitude)? onTap;
  final VoidCallback? onCameraMove;

  /// The user (or code) started moving the camera.
  final VoidCallback? onCameraMoveStarted;

  /// The camera came to rest; [center] is the map point under the screen
  /// centre (used by the fixed centre-pin location picker).
  final void Function(AppLatLng center)? onCameraIdle;
  final void Function(AppMapController controller)? onMapReady;
  final bool zoomControlsEnabled;
  final bool scrollGesturesEnabled;
  final bool zoomGesturesEnabled;
  final bool tiltGesturesEnabled;
  final bool rotateGesturesEnabled;
  final bool myLocationButtonEnabled;

  /// Google: `liteModeEnabled`. OSM: disables all interaction (static preview).
  final bool liteMode;

  /// JSON map style string (dark/light theme), Google path only.
  final String? googleMapStyle;

  /// OSM tile usage policy requires attribution to stay visible; only turn this
  /// off if an attribution is already shown elsewhere on the same screen.
  final bool showOsmAttribution;

  @override
  State<AppMapView> createState() => _AppMapViewState();
}

class _AppMapViewState extends State<AppMapView> {
  late final bool _isOsm;
  late final AppMapController _mapController;

  /// Last known Google camera target, reported by [AppMapView.onCameraIdle].
  late AppLatLng _googleTarget = widget.initialCenter;

  @override
  void initState() {
    super.initState();
    _isOsm = context.read<SystemSettingCubit>().isOpenStreetMap;
    _mapController = AppMapController(isOsm: _isOsm);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _isOsm ? _buildOsmMap() : _buildGoogleMap();

  Widget _buildGoogleMap() {
    final markers = widget.markers
        .map(
          (m) => gmaps.Marker(
            markerId: gmaps.MarkerId(m.id),
            position: gmaps.LatLng(m.position.latitude, m.position.longitude),
            icon: m.googleIcon ?? gmaps.BitmapDescriptor.defaultMarker,
            anchor: m.anchor,
            onTap: m.onTap,
            infoWindow: m.infoWindowTitle == null
                ? gmaps.InfoWindow.noText
                : gmaps.InfoWindow(title: m.infoWindowTitle),
          ),
        )
        .toSet();

    final polylines = <gmaps.Polyline>{};
    for (final p in widget.polylines) {
      final points = p.points
          .map((pt) => gmaps.LatLng(pt.latitude, pt.longitude))
          .toList();
      // Google Maps has no line border: draw a wider casing line underneath.
      if (p.borderColor != null && p.borderWidth > 0) {
        polylines.add(
          gmaps.Polyline(
            polylineId: gmaps.PolylineId('${p.id}_casing'),
            points: points,
            color: p.borderColor!,
            width: (p.width + p.borderWidth * 2).round(),
            startCap: gmaps.Cap.roundCap,
            endCap: gmaps.Cap.roundCap,
            jointType: gmaps.JointType.round,
            zIndex: 1,
          ),
        );
      }
      polylines.add(
        gmaps.Polyline(
          polylineId: gmaps.PolylineId(p.id),
          points: points,
          color: p.color,
          width: p.width.round(),
          startCap: gmaps.Cap.roundCap,
          endCap: gmaps.Cap.roundCap,
          jointType: gmaps.JointType.round,
          zIndex: 2,
        ),
      );
    }

    return gmaps.GoogleMap(
      style: widget.googleMapStyle,
      initialCameraPosition: gmaps.CameraPosition(
        target: gmaps.LatLng(
          widget.initialCenter.latitude,
          widget.initialCenter.longitude,
        ),
        zoom: widget.initialZoom,
      ),
      markers: markers,
      polylines: polylines,
      zoomControlsEnabled: widget.zoomControlsEnabled,
      scrollGesturesEnabled: widget.scrollGesturesEnabled,
      zoomGesturesEnabled: widget.zoomGesturesEnabled,
      tiltGesturesEnabled: widget.tiltGesturesEnabled,
      rotateGesturesEnabled: widget.rotateGesturesEnabled,
      myLocationButtonEnabled: widget.myLocationButtonEnabled,
      liteModeEnabled: widget.liteMode,
      minMaxZoomPreference: const gmaps.MinMaxZoomPreference(0, 18),
      onTap: widget.onTap == null
          ? null
          : (pos) => widget.onTap!(pos.latitude, pos.longitude),
      onCameraMove: (position) {
        _googleTarget = AppLatLng(
          position.target.latitude,
          position.target.longitude,
        );
        widget.onCameraMove?.call();
      },
      onCameraMoveStarted: widget.onCameraMoveStarted,
      onCameraIdle: widget.onCameraIdle == null
          ? null
          : () => widget.onCameraIdle!(_googleTarget),
      onMapCreated: (controller) {
        _mapController.attachGoogleController(controller);
        widget.onMapReady?.call(_mapController);
      },
    );
  }

  /// Maps flutter_map gesture events onto move-started / camera-idle.
  /// Programmatic moves (controller.move) have no end event, so they count
  /// as idle straight away.
  void _onOsmMapEvent(final fmap.MapEvent event) {
    if (event is fmap.MapEventMoveStart ||
        event is fmap.MapEventFlingAnimationStart ||
        event is fmap.MapEventDoubleTapZoomStart) {
      widget.onCameraMoveStarted?.call();
      return;
    }
    final bool ended =
        event is fmap.MapEventMoveEnd ||
        event is fmap.MapEventFlingAnimationEnd ||
        event is fmap.MapEventFlingAnimationNotStarted ||
        event is fmap.MapEventDoubleTapZoomEnd ||
        event is fmap.MapEventScrollWheelZoom ||
        (event is fmap.MapEventMove &&
            event.source == fmap.MapEventSource.mapController);
    if (ended) {
      widget.onCameraIdle?.call(
        AppLatLng(event.camera.center.latitude, event.camera.center.longitude),
      );
    }
  }

  Widget _buildOsmMap() {
    final osmMarkers = widget.markers
        .map(
          (m) => fmap.Marker(
            point: osm.LatLng(m.position.latitude, m.position.longitude),
            width: 40,
            height: 40,
            alignment: Alignment(
              (m.anchor.dx - 0.5) * 2,
              (m.anchor.dy - 0.5) * 2,
            ),
            child: GestureDetector(
              onTap: m.onTap,
              behavior: HitTestBehavior.translucent,
              child:
                  m.osmChild ??
                  const Icon(Icons.location_on, color: Colors.red, size: 40),
            ),
          ),
        )
        .toList();

    final osmPolylines = widget.polylines
        .map(
          (p) => fmap.Polyline(
            points: p.points
                .map((pt) => osm.LatLng(pt.latitude, pt.longitude))
                .toList(),
            color: p.color,
            strokeWidth: p.width,
            borderColor: p.borderColor ?? const Color(0x00000000),
            borderStrokeWidth: p.borderColor == null ? 0 : p.borderWidth,
          ),
        )
        .toList();

    final interactive = !widget.liteMode && widget.scrollGesturesEnabled;

    return fmap.FlutterMap(
      mapController: _mapController.osmController,
      options: fmap.MapOptions(
        initialCenter: osm.LatLng(
          widget.initialCenter.latitude,
          widget.initialCenter.longitude,
        ),
        initialZoom: widget.initialZoom,
        interactionOptions: fmap.InteractionOptions(
          flags: interactive
              ? fmap.InteractiveFlag.all
              : fmap.InteractiveFlag.none,
        ),
        onTap: widget.onTap == null
            ? null
            : (_, point) => widget.onTap!(point.latitude, point.longitude),
        onPositionChanged: widget.onCameraMove == null
            ? null
            : (_, __) => widget.onCameraMove!(),
        onMapEvent:
            widget.onCameraIdle == null && widget.onCameraMoveStarted == null
            ? null
            : _onOsmMapEvent,
        onMapReady: () => widget.onMapReady?.call(_mapController),
      ),
      children: [
        fmap.TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.services.khadamat',
        ),
        if (osmPolylines.isNotEmpty)
          fmap.PolylineLayer(polylines: osmPolylines),
        if (osmMarkers.isNotEmpty)
          fmap.MarkerLayer(markers: osmMarkers, rotate: true),
        if (widget.showOsmAttribution)
          const Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.all(2),
              child: Text(
                '© OpenStreetMap contributors',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: Colors.black87),
              ),
            ),
          ),
      ],
    );
  }
}
