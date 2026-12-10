import '../app/generalImports.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/realtimeTrackingClient.dart';

abstract class GetLiveTrackingDataState {}

class GetLiveTrackingDataInitial extends GetLiveTrackingDataState {}

class GetLiveTrackingDataLoading extends GetLiveTrackingDataState {}

class GetLiveTrackingDataSuccess extends GetLiveTrackingDataState {
  final LiveTrackingDataModel data;

  /// True while positions arrive in real time (Firebase), not by polling.
  final bool isRealtime;
  GetLiveTrackingDataSuccess(this.data, {this.isRealtime = false});
}

class GetLiveTrackingDataFailure extends GetLiveTrackingDataState {
  final String errorMessage;
  GetLiveTrackingDataFailure(this.errorMessage);
}

/// Live map data of one order.
///
/// Real time first: the technician's position is pushed by Firebase the
/// moment the server receives it. The REST API is still polled for the road
/// route, ETA and order status (every 15 s while real-time works, every 4 s
/// when it does not), so the map never depends on Firebase alone.
class GetLiveTrackingDataCubit extends Cubit<GetLiveTrackingDataState> {
  GetLiveTrackingDataCubit() : super(GetLiveTrackingDataInitial());

  final GetLiveTrackingDataRepository _repository =
      GetLiveTrackingDataRepository();
  final RealtimeTrackingClient _realtime = RealtimeTrackingClient(
    tokenUrl: RealtimeTrackingClient.customerTokenUrl,
  );

  /// While the technician is on the way and this screen is open, the
  /// customer's own position is shared with them (switchable on the map).
  static final ValueNotifier<bool> shareMyLocation = ValueNotifier<bool>(true);
  static const String _sharePrefKey = 'live_tracking_share_my_location';
  static bool _shareLoaded = false;

  /// The customer's choice, kept across app restarts (off stays off).
  static Future<void> loadShareSetting() async {
    if (_shareLoaded) return;
    _shareLoaded = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      shareMyLocation.value = prefs.getBool(_sharePrefKey) ?? true;
    } catch (_) {}
  }

  static Future<void> setShareMyLocation(final bool value) async {
    shareMyLocation.value = value;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sharePrefKey, value);
    } catch (_) {}
  }

  /// Switch flipped while this order is open: off clears the position on
  /// the server at once (technician's map drops it), on shares right away.
  void _onShareChanged() {
    final String? orderId = _orderId;
    if (orderId == null || isClosed) return;
    if (shareMyLocation.value) {
      _shareLocation(orderId);
    } else {
      _repository.stopCustomerLocation(orderId: orderId).catchError((_) {});
    }
  }

  static const Duration _shareInterval = Duration(seconds: 15);
  static const Duration _fastPoll = Duration(seconds: 4);
  static const Duration _slowPoll = Duration(seconds: 15);
  static const Duration _realtimeRetry = Duration(seconds: 30);

  Timer? _timer;
  Timer? _shareTimer;
  LiveTrackingDataModel? _lastKnownData;
  VoidCallback? onTransientError;
  bool _fetching = false;
  int _consecutiveFailures = 0;
  DateTime? _lastWarningAt;
  bool _sharing = false;
  bool _isRealtime = false;
  bool _connecting = false;
  DateTime _lastRealtimeAttempt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _orderId;

  void startPolling({required String orderId}) {
    _orderId = orderId;
    shareMyLocation.removeListener(_onShareChanged);
    shareMyLocation.addListener(_onShareChanged);
    // Read the saved choice before the first share happens.
    loadShareSetting().whenComplete(() {
      if (!isClosed) _fetch(orderId);
    });
    _restartPollTimer();
    _shareTimer?.cancel();
    _shareTimer = Timer.periodic(
      _shareInterval,
      (_) => _shareLocation(orderId),
    );
  }

  void _restartPollTimer() {
    final String? orderId = _orderId;
    if (orderId == null) return;
    _timer?.cancel();
    _timer = Timer.periodic(
      _isRealtime ? _slowPoll : _fastPoll,
      (_) => _fetch(orderId),
    );
  }

  Future<void> _fetch(String orderId) async {
    if (_fetching || isClosed) return;
    _fetching = true;
    if (_lastKnownData == null && state is! GetLiveTrackingDataLoading) {
      if (!isClosed) emit(GetLiveTrackingDataLoading());
    }
    try {
      final data = await _repository.getLiveTrackingData(orderId: orderId);
      _consecutiveFailures = 0;
      final bool firstData = _lastKnownData == null;
      // Real time is usually ahead of the poll: keep its newer position.
      _lastKnownData = _isRealtime && _lastKnownData != null
          ? LiveTrackingDataModel(
              id: data.id,
              orderId: data.orderId,
              latitude: _lastKnownData!.latitude,
              longitude: _lastKnownData!.longitude,
              updatedAt: data.updatedAt,
              routePoints: data.routePoints,
              etaMinutes: data.etaMinutes,
              distanceMeters: data.distanceMeters,
              orderStatus: data.orderStatus,
            )
          : data;
      if (!isClosed)
        emit(
          GetLiveTrackingDataSuccess(_lastKnownData!, isRealtime: _isRealtime),
        );
      if (firstData) _shareLocation(orderId);
      _maybeConnectRealtime(orderId, data.orderStatus);
    } catch (e) {
      if (_lastKnownData == null && !isClosed) {
        emit(GetLiveTrackingDataFailure(e.toString()));
      } else {
        _consecutiveFailures++;
        final now = DateTime.now();
        if (!isClosed &&
            _consecutiveFailures >= 3 &&
            (_lastWarningAt == null ||
                now.difference(_lastWarningAt!) >=
                    const Duration(minutes: 1))) {
          _lastWarningAt = now;
          onTransientError?.call();
        }
      }
    } finally {
      _fetching = false;
    }
  }

  void _maybeConnectRealtime(String orderId, String? status) {
    if (_isRealtime || _connecting || isClosed) return;
    if (status != null && status != 'on_the_way' && status != 'arrived') return;
    if (DateTime.now().difference(_lastRealtimeAttempt) < _realtimeRetry)
      return;
    _lastRealtimeAttempt = DateTime.now();
    _connecting = true;
    _realtime
        .start(
          orderId: orderId,
          onUpdate: (update) {
            final RealtimePoint? t = update.technician;
            if (t == null || _lastKnownData == null || isClosed) return;
            _lastKnownData = _lastKnownData!.withTechnician(
              t.latitude,
              t.longitude,
            );
            emit(GetLiveTrackingDataSuccess(_lastKnownData!, isRealtime: true));
          },
          onError: _onRealtimeLost,
        )
        .then((ok) {
          _connecting = false;
          if (isClosed) {
            _realtime.stop();
            return;
          }
          if (ok) {
            _isRealtime = true;
            _restartPollTimer();
          }
        });
  }

  void _onRealtimeLost() {
    _isRealtime = false;
    _realtime.stop();
    if (!isClosed) _restartPollTimer();
  }

  /// Uses location only if the customer already allowed it (no prompt here).
  Future<void> _shareLocation(String orderId) async {
    if (_sharing || !shareMyLocation.value || _lastKnownData == null) return;
    final String status = _lastKnownData!.orderStatus ?? 'on_the_way';
    if (status != 'on_the_way' && status != 'arrived') return;
    _sharing = true;
    try {
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse)
        return;
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final bool keep = await _repository.updateCustomerLocation(
        orderId: orderId,
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (!keep) {
        _shareTimer?.cancel();
        _shareTimer = null;
      }
    } catch (_) {
      // Sharing is best effort; the map keeps working without it.
    } finally {
      _sharing = false;
    }
  }

  void stopPolling() {
    shareMyLocation.removeListener(_onShareChanged);
    _timer?.cancel();
    _timer = null;
    _shareTimer?.cancel();
    _shareTimer = null;
    _isRealtime = false;
    _realtime.stop();
  }

  @override
  Future<void> close() {
    shareMyLocation.removeListener(_onShareChanged);
    _timer?.cancel();
    _shareTimer?.cancel();
    _realtime.stop();
    return super.close();
  }
}
