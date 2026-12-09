import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/ride.dart';
import '../../services/realtime_service.dart';
import '../providers/booking_dependencies.dart';
import 'booking_state.dart';

class BookingController extends Notifier<BookingState> {
  StreamSubscription<RideRealtimeEvent>? _realtimeSub;
  StreamSubscription<WsConnectionState>? _wsStateSub;
  StreamSubscription<bool>? _connectivitySub;
  Timer? _staleLocationTimer;
  int _idempotencySeq = 0;

  @override
  BookingState build() {
    final categories = ref.read(getRideCategoriesProvider).call();
    final connectivity = ref.read(connectivityServiceProvider);
    final realtime = ref.read(realtimeServiceProvider);

    _connectivitySub?.cancel();
    _connectivitySub = connectivity.onConnectivityChanged.listen((online) {
      if (!online) {
        state = state.copyWith(
          isOnline: false,
          errorMessage: state.isBookingInFlight
              ? 'Internet connection lost during booking. Your trip details are saved.'
              : state.errorMessage,
        );
      } else {
        state = state.copyWith(
          isOnline: true,
          clearError: true,
        );
        if (state.rideId != null && state.status.isActiveRide) {
          syncActiveRide();
        }
      }
    });

    _wsStateSub?.cancel();
    _wsStateSub = realtime.connectionStateStream.listen((wsState) {
      state = state.copyWith(wsConnectionState: wsState);
    });

    _realtimeSub?.cancel();
    _realtimeSub = realtime.events.listen(_handleRealtimeEvent);

    ref.onDispose(() {
      _realtimeSub?.cancel();
      _wsStateSub?.cancel();
      _connectivitySub?.cancel();
      _staleLocationTimer?.cancel();
    });

    return BookingState(
      categories: categories,
      selectedCategory: categories.isNotEmpty ? categories.first : null,
      isOnline: connectivity.isOnline,
      wsConnectionState: realtime.currentConnectionState,
    );
  }

  List<RideCategory> get categories => state.categories;

  Future<void> loadNearbyDrivers() async {
    state = state.copyWith(isLoadingNearby: true, clearError: true);
    try {
      final drivers = await ref
          .read(getNearbyDriversProvider)
          .call(lat: 24.8607, lng: 67.0011);
      state = state.copyWith(
        nearbyDrivers: drivers,
        isLoadingNearby: false,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isLoadingNearby: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingNearby: false,
        errorMessage: 'Failed to load nearby drivers: $e',
      );
    }
  }

  void setPickup(String value) {
    state = state.copyWith(
      pickup: value,
      status: BookingStatus.selecting,
      clearEstimate: true,
      clearError: true,
    );
  }

  void setDestination(String value) {
    state = state.copyWith(
      destination: value,
      status: BookingStatus.selecting,
      clearEstimate: true,
      clearError: true,
    );
  }

  void swapLocations() {
    if (state.destination.trim().isEmpty) return;
    state = state.copyWith(
      pickup: state.destination,
      destination: state.pickup,
      clearEstimate: true,
      clearError: true,
    );
  }

  void selectCategory(RideCategory value) {
    state = state.copyWith(
      selectedCategory: value,
      status: BookingStatus.estimated,
      clearEstimate: true,
      clearIdempotencyKey: true,
      clearError: true,
    );
  }

  Future<void> estimateFare() async {
    final category = state.selectedCategory ?? state.categories.firstOrNull;
    if (category == null) {
      state = state.copyWith(
        status: BookingStatus.error,
        errorMessage: 'No ride categories available.',
      );
      return;
    }

    if (state.pickup.trim().isEmpty || state.destination.trim().isEmpty) {
      state = state.copyWith(
        errorMessage: 'Please enter both pickup and destination.',
      );
      return;
    }

    state = state.copyWith(isEstimating: true, clearError: true);
    try {
      final estimate = await ref.read(estimateRideProvider).call(
            pickup: state.pickup.trim(),
            destination: state.destination.trim(),
            categoryId: category.id,
          );
      state = state.copyWith(
        fareEstimate: estimate,
        selectedCategory: category,
        status: BookingStatus.estimated,
        isEstimating: false,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isEstimating: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isEstimating: false,
        errorMessage: 'Unexpected error calculating fare: $e',
      );
    }
  }

  /// Creates a ride idempotently and prevents duplicate bookings on rapid taps.
  Future<bool> confirmBooking() async {
    if (state.isBookingInFlight || state.status.isActiveRide) {
      return false;
    }

    final category = state.selectedCategory ?? state.categories.firstOrNull;
    if (category == null) {
      state = state.copyWith(
        status: BookingStatus.error,
        errorMessage: 'Please select a ride category first.',
      );
      return false;
    }

    // Reuse existing idempotency key if retrying a failed booking for the same intent.
    final key = state.idempotencyKey ?? _nextIdempotencyKey();

    state = state.copyWith(
      isBookingInFlight: true,
      status: BookingStatus.confirming,
      idempotencyKey: key,
      clearError: true,
      clearDriverCancelledReason: true,
    );

    final isOnline = await ref.read(connectivityServiceProvider).checkNow();
    if (!isOnline) {
      state = state.copyWith(
        isOnline: false,
        isBookingInFlight: false,
        status: BookingStatus.estimated,
        idempotencyKey: key,
        errorMessage:
            'No internet connection. Your trip details are saved — tap Retry when back online.',
      );
      return false;
    }

    try {
      final ride = await ref.read(createRideProvider).call(
            pickup: state.pickup.trim(),
            destination: state.destination.trim(),
            categoryId: category.id,
            idempotencyKey: key,
          );

      state = state.copyWith(
        rideId: ride.id,
        activeRide: ride,
        selectedCategory: ride.category,
        driver: ride.driver,
        driverLocation: ride.driverLocation,
        driverEtaMinutes: ride.etaMinutes,
        routeProgress: ride.routeProgress,
        status: ride.status,
        isBookingInFlight: false,
        isDriverLocationStale: false,
        clearIdempotencyKey: true,
      );

      await ref.read(realtimeServiceProvider).connect(ride.id);
      return true;
    } on AppException catch (e) {
      // Preserve draft & idempotencyKey so user can safely retry when online.
      state = state.copyWith(
        isBookingInFlight: false,
        status: BookingStatus.estimated,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isBookingInFlight: false,
        status: BookingStatus.estimated,
        errorMessage: 'Unable to complete booking: $e',
      );
      return false;
    }
  }

  Future<void> retrySearchAfterDriverCancel() async {
    state = state.copyWith(
      clearRideId: true,
      clearActiveRide: true,
      clearDriver: true,
      clearDriverLocation: true,
      clearDriverCancelledReason: true,
      clearIdempotencyKey: true,
      status: BookingStatus.estimated,
    );
    await confirmBooking();
  }

  Future<bool> cancelRide({String? reason}) async {
    if (state.isCancelling) return false;

    if (state.status == BookingStatus.completed) {
      state = state.copyWith(
        errorMessage: 'This ride is already completed and cannot be cancelled.',
      );
      return false;
    }

    final rideId = state.rideId;
    if (rideId == null) {
      await ref.read(realtimeServiceProvider).disconnect();
      _staleLocationTimer?.cancel();
      state = state.copyWith(status: BookingStatus.cancelled);
      return true;
    }

    state = state.copyWith(isCancelling: true, clearError: true);
    try {
      final cancelled = await ref
          .read(cancelRideProvider)
          .call(rideId, reason: reason ?? 'Cancelled by passenger');
      await ref.read(realtimeServiceProvider).disconnect();
      _staleLocationTimer?.cancel();
      state = state.copyWith(
        activeRide: cancelled,
        status: cancelled.status,
        isCancelling: false,
      );
      return true;
    } on RideConflictException catch (e) {
      // Server says ride is already completed; reconcile immediately.
      state = state.copyWith(
        isCancelling: false,
        errorMessage: e.message,
      );
      await syncActiveRide();
      return false;
    } on AppException catch (e) {
      state = state.copyWith(
        isCancelling: false,
        errorMessage: e.message,
      );
      return false;
    }
  }

  /// Called when app resumes from background or reconnects to network.
  Future<void> onAppResumed() async {
    final rideId = state.rideId;
    if (rideId == null) return;
    await syncActiveRide();
    if (state.status.isActiveRide &&
        ref.read(connectivityServiceProvider).isOnline) {
      final realtime = ref.read(realtimeServiceProvider);
      if (realtime.currentConnectionState == WsConnectionState.disconnected) {
        await realtime.connect(rideId);
      }
    }
  }

  Future<void> syncActiveRide() async {
    final rideId = state.rideId;
    if (rideId == null) return;
    try {
      final latest = await ref.read(getRideDetailsProvider).call(rideId);
      state = state.copyWith(
        activeRide: latest,
        status: latest.status,
        driver: latest.driver,
        driverLocation: latest.driverLocation ?? state.driverLocation,
        driverEtaMinutes: latest.etaMinutes,
        routeProgress: latest.routeProgress,
        clearDriver: latest.driver == null,
      );
      if (latest.status.isTerminal) {
        _staleLocationTimer?.cancel();
        await ref.read(realtimeServiceProvider).disconnect();
      }
    } on AppException catch (e) {
      state = state.copyWith(errorMessage: e.message);
    }
  }

  void _handleRealtimeEvent(RideRealtimeEvent event) {
    if (event.rideId != state.rideId) return;

    switch (event) {
      case DriverAssignedEvent(:final driver, :final etaMinutes):
        state = state.copyWith(
          driver: driver,
          driverLocation: driver.location,
          driverEtaMinutes: etaMinutes,
          status: BookingStatus.driverAssigned,
          isDriverLocationStale: false,
          lastLocationUpdateAt: event.timestamp,
          clearError: true,
        );
        _resetStaleLocationWatchdog();

      case DriverLocationEvent(
          :final location,
          :final etaMinutes,
          :final routeProgress,
        ):
        state = state.copyWith(
          driverLocation: location,
          driverEtaMinutes: etaMinutes,
          routeProgress: routeProgress,
          isDriverLocationStale: false,
          lastLocationUpdateAt: event.timestamp,
        );
        _resetStaleLocationWatchdog();

      case RideStatusChangedEvent(:final status):
        if (state.status.isTerminal) return;
        state = state.copyWith(status: status);
        if (status == BookingStatus.driverAssigned ||
            status == BookingStatus.arriving ||
            status == BookingStatus.inProgress) {
          _resetStaleLocationWatchdog();
        }

      case DriverCancelledEvent(:final reason):
        _staleLocationTimer?.cancel();
        state = state.copyWith(
          status: BookingStatus.driverCancelled,
          driverCancelledReason: reason,
          isDriverLocationStale: false,
          clearDriver: true,
          clearDriverLocation: true,
        );

      case RideCompletedEvent(:final finalFare, :final distanceKm, :final durationMin):
        _staleLocationTimer?.cancel();
        final updatedRide = state.activeRide?.copyWith(
          status: BookingStatus.completed,
          fare: finalFare,
          distanceKm: distanceKm,
          durationMin: durationMin,
          routeProgress: 1.0,
          etaMinutes: 0,
        );
        state = state.copyWith(
          activeRide: updatedRide,
          status: BookingStatus.completed,
          routeProgress: 1.0,
          driverEtaMinutes: 0,
          isDriverLocationStale: false,
        );
        ref.read(realtimeServiceProvider).disconnect();
    }
  }

  void _resetStaleLocationWatchdog() {
    _staleLocationTimer?.cancel();
    if (!state.status.isActiveRide || state.status == BookingStatus.searching) {
      return;
    }
    final threshold = ref.read(locationStaleThresholdProvider);
    _staleLocationTimer = Timer(threshold, () {
      if (state.status == BookingStatus.driverAssigned ||
          state.status == BookingStatus.arriving ||
          state.status == BookingStatus.inProgress) {
        state = state.copyWith(isDriverLocationStale: true);
      }
    });
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> reset() async {
    _staleLocationTimer?.cancel();
    await ref.read(realtimeServiceProvider).disconnect();
    state = BookingState(
      categories: state.categories,
      selectedCategory: state.categories.firstOrNull,
      nearbyDrivers: state.nearbyDrivers,
      isOnline: ref.read(connectivityServiceProvider).isOnline,
    );
  }

  String _nextIdempotencyKey() {
    _idempotencySeq += 1;
    return 'req-${DateTime.now().microsecondsSinceEpoch}-$_idempotencySeq';
  }
}
