import 'dart:async';
import 'dart:convert';
import '../data/mock/mock_backend_engine.dart';
import '../data/models/booking_models.dart';
import '../domain/entities/ride.dart';
import 'connectivity_service.dart';

enum WsConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

abstract interface class RideRealtimeService {
  WsConnectionState get currentConnectionState;
  Stream<WsConnectionState> get connectionStateStream;
  Stream<RideRealtimeEvent> get events;
  bool get isLocationUpdatesPaused;

  Future<void> connect(String rideId);
  Future<void> disconnect();
  void pauseLocationUpdates();
  void resumeLocationUpdates();
  void simulateDriverCancel(String rideId, {String reason});
  void dispose();
}

class SimulatedWebSocketService implements RideRealtimeService {
  SimulatedWebSocketService({
    required this.backendEngine,
    required this.connectivityService,
    this.assignDelay = const Duration(seconds: 2),
    this.arrivingDelay = const Duration(seconds: 3),
    this.startRideDelay = const Duration(seconds: 3),
    this.completeRideDelay = const Duration(seconds: 6),
    this.locationInterval = const Duration(seconds: 2),
  }) {
    _connectivitySub =
        connectivityService.onConnectivityChanged.listen((online) {
      if (!online) {
        _setConnectionState(WsConnectionState.disconnected);
      } else if (_activeRideId != null &&
          _connectionState == WsConnectionState.disconnected) {
        _setConnectionState(WsConnectionState.reconnecting);
        Future<void>.delayed(const Duration(milliseconds: 250), () {
          if (_activeRideId != null && connectivityService.isOnline) {
            _setConnectionState(WsConnectionState.connected);
          }
        });
      }
    });
  }

  final MockBackendEngine backendEngine;
  final ConnectivityService connectivityService;
  final Duration assignDelay;
  final Duration arrivingDelay;
  final Duration startRideDelay;
  final Duration completeRideDelay;
  final Duration locationInterval;

  final _eventController = StreamController<RideRealtimeEvent>.broadcast();
  final _connectionController = StreamController<WsConnectionState>.broadcast();

  StreamSubscription<bool>? _connectivitySub;
  final List<Timer> _lifecycleTimers = [];
  Timer? _locationTimer;

  WsConnectionState _connectionState = WsConnectionState.disconnected;
  String? _activeRideId;
  bool _locationPaused = false;
  int _locationTick = 0;

  @override
  WsConnectionState get currentConnectionState => _connectionState;

  @override
  Stream<WsConnectionState> get connectionStateStream =>
      _connectionController.stream;

  @override
  Stream<RideRealtimeEvent> get events => _eventController.stream;

  @override
  bool get isLocationUpdatesPaused => _locationPaused;

  @override
  Future<void> connect(String rideId) async {
    await disconnect();
    _activeRideId = rideId;
    _locationPaused = false;
    _locationTick = 0;
    _setConnectionState(WsConnectionState.connecting);

    if (!connectivityService.isOnline) {
      _setConnectionState(WsConnectionState.disconnected);
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (_activeRideId != rideId) return;
    _setConnectionState(WsConnectionState.connected);

    _scheduleLifecycle(rideId);
  }

  void _scheduleLifecycle(String rideId) {
    _cancelTimers();

    final ride = backendEngine.getRideSync(rideId);
    if (ride == null || ride.status.isTerminal) return;

    // 1. Driver assigned
    if (ride.status == BookingStatus.searching ||
        ride.status == BookingStatus.requested) {
      _lifecycleTimers.add(Timer(assignDelay, () {
        final current = backendEngine.getRideSync(rideId);
        if (current == null || current.status.isTerminal) return;
        final driver = MockBackendEngine.defaultDriver;
        backendEngine.updateRideFromRealtime(
          rideId: rideId,
          status: BookingStatus.driverAssigned,
          driver: driver,
          driverLocation: driver.location,
          etaMinutes: 4,
          routeProgress: 0.05,
        );
        _emitFrame({
          'type': 'driver_assigned',
          'rideId': rideId,
          'timestamp': DateTime.now().toIso8601String(),
          'driver': driver.toJson(),
          'etaMinutes': 4,
        });
        _startLocationLoop(rideId);
      }));

      // 2. Driver arriving
      _lifecycleTimers.add(Timer(assignDelay + arrivingDelay, () {
        final current = backendEngine.getRideSync(rideId);
        if (current == null ||
            current.status.isTerminal ||
            current.status == BookingStatus.searching) {
          return;
        }
        backendEngine.updateRideFromRealtime(
          rideId: rideId,
          status: BookingStatus.arriving,
          etaMinutes: 1,
          routeProgress: 0.25,
        );
        _emitFrame({
          'type': 'ride_status_update',
          'rideId': rideId,
          'timestamp': DateTime.now().toIso8601String(),
          'status': 'arriving',
          'message': 'Your driver is arriving at the pickup point.',
        });
      }));

      // 3. Ride started
      _lifecycleTimers
          .add(Timer(assignDelay + arrivingDelay + startRideDelay, () {
        final current = backendEngine.getRideSync(rideId);
        if (current == null ||
            current.status.isTerminal ||
            current.status == BookingStatus.searching) {
          return;
        }
        backendEngine.updateRideFromRealtime(
          rideId: rideId,
          status: BookingStatus.inProgress,
          etaMinutes: current.durationMin,
          routeProgress: 0.35,
        );
        _emitFrame({
          'type': 'ride_status_update',
          'rideId': rideId,
          'timestamp': DateTime.now().toIso8601String(),
          'status': 'in_progress',
          'message': 'Trip started. Heading to destination.',
        });
      }));

      // 4. Ride completed
      _lifecycleTimers.add(Timer(
        assignDelay + arrivingDelay + startRideDelay + completeRideDelay,
        () {
          final current = backendEngine.getRideSync(rideId);
          if (current == null || current.status.isTerminal) return;
          backendEngine.updateRideFromRealtime(
            rideId: rideId,
            status: BookingStatus.completed,
            etaMinutes: 0,
            routeProgress: 1.0,
          );
          _emitFrame({
            'type': 'ride_completed',
            'rideId': rideId,
            'timestamp': DateTime.now().toIso8601String(),
            'finalFare': current.fare,
            'distanceKm': current.distanceKm,
            'durationMin': current.durationMin,
          });
          _cancelTimers();
        },
      ));
    } else if (!ride.status.isTerminal) {
      _startLocationLoop(rideId);
    }
  }

  void _startLocationLoop(String rideId) {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(locationInterval, (_) {
      if (_locationPaused || !connectivityService.isOnline) return;
      final current = backendEngine.getRideSync(rideId);
      if (current == null || current.status.isTerminal) {
        _locationTimer?.cancel();
        return;
      }

      _locationTick += 1;
      final progress = (current.routeProgress + 0.12).clamp(0.05, 0.95);
      final eta = (current.etaMinutes > 1) ? current.etaMinutes - 1 : 1;
      final point = LatLngPointModel(
        lat: 24.8607 + (_locationTick * 0.0012),
        lng: 67.0011 + (_locationTick * 0.0015),
        heading: 42,
      );

      backendEngine.updateRideFromRealtime(
        rideId: rideId,
        driverLocation: point,
        etaMinutes: eta,
        routeProgress: progress,
      );

      _emitFrame({
        'type': 'driver_location_update',
        'rideId': rideId,
        'timestamp': DateTime.now().toIso8601String(),
        'location': point.toJson(),
        'etaMinutes': eta,
        'routeProgress': progress,
      });
    });
  }

  @override
  void pauseLocationUpdates() {
    _locationPaused = true;
  }

  @override
  void resumeLocationUpdates() {
    _locationPaused = false;
  }

  @override
  void simulateDriverCancel(
    String rideId, {
    String reason = 'Driver had an unexpected delay and cancelled the trip.',
  }) {
    _cancelTimers();
    backendEngine.updateRideFromRealtime(
      rideId: rideId,
      status: BookingStatus.driverCancelled,
      clearDriver: true,
    );
    _emitFrame({
      'type': 'driver_cancelled',
      'rideId': rideId,
      'timestamp': DateTime.now().toIso8601String(),
      'reason': reason,
    });
  }

  void _emitFrame(Map<String, dynamic> payload) {
    if (_eventController.isClosed || !connectivityService.isOnline) return;
    final rawJson = jsonEncode(payload);
    final decoded = jsonDecode(rawJson);
    final event = RideRealtimeEventCodec.fromJson(decoded);
    _eventController.add(event);
  }

  void _setConnectionState(WsConnectionState state) {
    _connectionState = state;
    if (!_connectionController.isClosed) {
      _connectionController.add(state);
    }
  }

  void _cancelTimers() {
    for (final timer in _lifecycleTimers) {
      timer.cancel();
    }
    _lifecycleTimers.clear();
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  @override
  Future<void> disconnect() async {
    _cancelTimers();
    _activeRideId = null;
    _setConnectionState(WsConnectionState.disconnected);
  }

  @override
  void dispose() {
    _cancelTimers();
    _connectivitySub?.cancel();
    _eventController.close();
    _connectionController.close();
  }
}
