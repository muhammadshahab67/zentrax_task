import 'dart:async';
import 'dart:io';

typedef ConnectivityProbe = Future<bool> Function();

abstract interface class ConnectivityService {
  bool get isOnline;
  bool? get simulatedOverride;
  Stream<bool> get onConnectivityChanged;

  /// Performs an immediate real-time internet check (unless simulated override is set).
  Future<bool> checkNow();

  /// Sets or clears a manual override for testing/simulation (`null` = live probe).
  void setOnline(bool? online);

  void dispose();
}

/// Checks real-time internet connectivity via lightweight network probes
/// and supports an optional simulation override for testing.
class RealtimeConnectivityService implements ConnectivityService {
  RealtimeConnectivityService({
    bool initialOnline = true,
    Duration pollInterval = const Duration(seconds: 4),
    ConnectivityProbe? probe,
    bool startPolling = true,
  })  : _isOnline = initialOnline,
        _probe = probe ?? defaultProbe {
    if (startPolling) {
      unawaited(checkNow());
      _pollTimer = Timer.periodic(pollInterval, (_) => unawaited(checkNow()));
    }
  }

  final ConnectivityProbe _probe;
  final _controller = StreamController<bool>.broadcast();
  Timer? _pollTimer;
  bool _isOnline;
  bool? _simulatedOverride;
  Future<bool>? _inFlightCheck;

  @override
  bool get isOnline => _simulatedOverride ?? _isOnline;

  @override
  bool? get simulatedOverride => _simulatedOverride;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  @override
  Future<bool> checkNow() {
    if (_simulatedOverride != null) {
      return Future.value(_simulatedOverride!);
    }
    return _inFlightCheck ??= _performProbe();
  }

  Future<bool> _performProbe() async {
    try {
      final reachable = await _probe();
      _updateStatus(reachable);
      return isOnline;
    } finally {
      _inFlightCheck = null;
    }
  }

  @override
  void setOnline(bool? online) {
    final previousEffective = isOnline;
    _simulatedOverride = online;
    final nextEffective = isOnline;
    if (previousEffective != nextEffective && !_controller.isClosed) {
      _controller.add(nextEffective);
    }
    if (online == null) {
      unawaited(checkNow());
    }
  }

  void _updateStatus(bool reachable) {
    if (_simulatedOverride != null) {
      _isOnline = reachable;
      return;
    }
    if (_isOnline == reachable) return;
    _isOnline = reachable;
    if (!_controller.isClosed) {
      _controller.add(reachable);
    }
  }

  static Future<bool> defaultProbe() async {
    try {
      final socket = await Socket.connect(
        '1.1.1.1',
        53,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      return true;
    } catch (_) {
      try {
        final result = await InternetAddress.lookup('google.com')
            .timeout(const Duration(seconds: 2));
        return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
      } catch (_) {
        return false;
      }
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _controller.close();
  }
}

/// Kept for backwards compatibility with existing references/tests.
class SimulatedConnectivityService extends RealtimeConnectivityService {
  SimulatedConnectivityService({
    super.initialOnline = true,
    ConnectivityProbe? probe,
    super.startPolling = false,
  }) : super(probe: probe ?? (() async => initialOnline));
}
