class LiveTrackingDataModel {
  final int id;
  final int orderId;
  final double latitude;
  final double longitude;
  final String updatedAt;

  /// Road route from the technician to the service address (newer server,
  /// only while on the way): [lat, lng] pairs.
  final List<List<double>> routePoints;
  final int? etaMinutes;
  final int? distanceMeters;

  /// on_the_way | arrived | ... (newer server).
  final String? orderStatus;

  const LiveTrackingDataModel({
    required this.id,
    required this.orderId,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    this.routePoints = const [],
    this.etaMinutes,
    this.distanceMeters,
    this.orderStatus,
  });

  bool get hasRoute => routePoints.length >= 2;

  /// Same data with the technician moved (real-time update between polls).
  LiveTrackingDataModel withTechnician(final double lat, final double lng) =>
      LiveTrackingDataModel(
        id: id,
        orderId: orderId,
        latitude: lat,
        longitude: lng,
        updatedAt: updatedAt,
        routePoints: routePoints,
        etaMinutes: etaMinutes,
        distanceMeters: distanceMeters,
        orderStatus: orderStatus,
      );

  factory LiveTrackingDataModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    final route = data['route'];
    final List<List<double>> points = [];
    if (route is Map && route['points'] is List) {
      for (final p in route['points'] as List) {
        if (p is List && p.length >= 2) {
          final double? lat = double.tryParse(p[0].toString());
          final double? lng = double.tryParse(p[1].toString());
          if (lat != null && lng != null) points.add([lat, lng]);
        }
      }
    }
    return LiveTrackingDataModel(
      id: int.tryParse(data['id']?.toString() ?? '') ?? 0,
      orderId: int.tryParse(data['order_id']?.toString() ?? '') ?? 0,
      latitude: double.tryParse(data['latitude']?.toString() ?? '') ?? 0,
      longitude: double.tryParse(data['longitude']?.toString() ?? '') ?? 0,
      updatedAt: data['updated_at']?.toString() ?? '',
      routePoints: points,
      etaMinutes: route is Map
          ? int.tryParse(route['eta_minutes']?.toString() ?? '')
          : null,
      distanceMeters: route is Map
          ? int.tryParse(route['distance_meters']?.toString() ?? '')
          : null,
      orderStatus: data['order_status']?.toString(),
    );
  }
}
