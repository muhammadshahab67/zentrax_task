import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_booking_app/core/errors/app_exception.dart';
import 'package:ride_booking_app/core/network/api_client.dart';
import 'package:ride_booking_app/features/booking/data/mock/mock_backend_engine.dart';
import 'package:ride_booking_app/features/booking/data/mock/mock_backend_interceptor.dart';
import 'package:ride_booking_app/features/booking/domain/entities/ride.dart';
import 'package:ride_booking_app/features/booking/presentation/providers/booking_providers.dart';
import 'package:ride_booking_app/features/booking/services/connectivity_service.dart';
import 'package:ride_booking_app/features/booking/services/realtime_service.dart';

ProviderContainer _createTestContainer({
  Duration staleThreshold = const Duration(milliseconds: 120),
  Duration locationInterval = const Duration(milliseconds: 40),
  Duration assignDelay = const Duration(milliseconds: 40),
  Duration arrivingDelay = const Duration(milliseconds: 60),
  Duration startRideDelay = const Duration(milliseconds: 60),
  Duration completeRideDelay = const Duration(milliseconds: 120),
}) {
  final engine = MockBackendEngine();
  final connectivity = SimulatedConnectivityService();

  return ProviderContainer(
    overrides: [
      mockBackendEngineProvider.overrideWithValue(engine),
      connectivityServiceProvider.overrideWithValue(connectivity),
      locationStaleThresholdProvider.overrideWithValue(staleThreshold),
      apiClientProvider.overrideWith((ref) {
        final auth = ref.watch(authServiceProvider);
        return ApiClient(
          authService: auth,
          retryDelay: Duration.zero,
          mockInterceptor: MockBackendInterceptor(
            engine: engine,
            connectivityService: connectivity,
            authService: auth,
            simulatedDelay: Duration.zero,
          ),
        );
      }),
      realtimeServiceProvider.overrideWith((ref) {
        final service = SimulatedWebSocketService(
          backendEngine: engine,
          connectivityService: connectivity,
          assignDelay: assignDelay,
          arrivingDelay: arrivingDelay,
          startRideDelay: startRideDelay,
          completeRideDelay: completeRideDelay,
          locationInterval: locationInterval,
        );
        ref.onDispose(service.dispose);
        return service;
      }),
    ],
  );
}

void main() {
  group('REST API & Reliability Edge Cases', () {
    test('REST endpoints estimate, create, get, nearby, and cancel work',
        () async {
      final container = _createTestContainer();
      addTearDown(container.dispose);

      final repo = container.read(bookingRepositoryProvider);

      final nearby = await repo.getNearbyDrivers(lat: 24.86, lng: 67.00);
      expect(nearby, isNotEmpty);

      final estimate = await repo.estimateRide(
        pickup: 'Current location',
        destination: 'Airport Terminal',
        categoryId: 'comfort',
      );
      expect(estimate.categoryId, 'comfort');
      expect(estimate.totalFare, greaterThan(0));

      final ride = await repo.createRide(
        pickup: 'Current location',
        destination: 'Airport Terminal',
        categoryId: 'comfort',
        idempotencyKey: 'key-1',
      );
      expect(ride.status, BookingStatus.searching);

      final fetched = await repo.getRideDetails(ride.id);
      expect(fetched.id, ride.id);

      final cancelled = await repo.cancelRide(ride.id, reason: 'Changed mind');
      expect(cancelled.status, BookingStatus.cancelled);
    });

    test('Duplicate booking prevention on rapid taps & idempotency key',
        () async {
      final container = _createTestContainer();
      addTearDown(container.dispose);

      final engine = container.read(mockBackendEngineProvider);
      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Home');
      controller.setDestination('City Center');

      // Simulate rapid multiple taps at once
      final results = await Future.wait([
        controller.confirmBooking(),
        controller.confirmBooking(),
        controller.confirmBooking(),
      ]);

      expect(results.where((r) => r == true).length, 1);
      expect(engine.createdRideCount, 1);

      // Direct repository call with same idempotencyKey also returns same ride
      final repo = container.read(bookingRepositoryProvider);
      final r1 = await repo.createRide(
        pickup: 'A',
        destination: 'B',
        categoryId: 'economy',
        idempotencyKey: 'same-key',
      );
      final r2 = await repo.createRide(
        pickup: 'A',
        destination: 'B',
        categoryId: 'economy',
        idempotencyKey: 'same-key',
      );
      expect(r1.id, r2.id);
      expect(engine.createdRideCount, 2);
    });

    test('Customer loses internet connection during booking and retries safely',
        () async {
      final container = _createTestContainer();
      addTearDown(container.dispose);

      final connectivity = container.read(connectivityServiceProvider);
      final engine = container.read(mockBackendEngineProvider);
      final controller = container.read(bookingControllerProvider.notifier);

      controller.setPickup('Current location');
      controller.setDestination('Shopping Mall');

      connectivity.setOnline(false);
      final firstAttempt = await controller.confirmBooking();
      expect(firstAttempt, isFalse);

      var state = container.read(bookingControllerProvider);
      expect(state.errorMessage, isNotNull);
      expect(state.idempotencyKey, isNotNull);
      expect(state.destination, 'Shopping Mall');
      expect(engine.createdRideCount, 0);

      // Reconnect and retry
      connectivity.setOnline(true);
      final retryAttempt = await controller.confirmBooking();
      expect(retryAttempt, isTrue);

      state = container.read(bookingControllerProvider);
      expect(state.rideId, isNotNull);
      expect(state.status, BookingStatus.searching);
      expect(engine.createdRideCount, 1);
    });

    test('WebSocket lifecycle progresses from searching to completed',
        () async {
      final container = _createTestContainer(
        assignDelay: const Duration(milliseconds: 30),
        arrivingDelay: const Duration(milliseconds: 40),
        startRideDelay: const Duration(milliseconds: 40),
        completeRideDelay: const Duration(milliseconds: 60),
        locationInterval: const Duration(milliseconds: 25),
      );
      addTearDown(container.dispose);

      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Current location');
      controller.setDestination('City Center');

      final ok = await controller.confirmBooking();
      expect(ok, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 280));
      final state = container.read(bookingControllerProvider);
      expect(state.status, BookingStatus.completed);
      expect(state.driver, isNotNull);
      expect(state.routeProgress, 1.0);
    });

    test('Driver cancels after accepting the ride', () async {
      final container = _createTestContainer(
        assignDelay: const Duration(milliseconds: 30),
        arrivingDelay: const Duration(seconds: 5),
      );
      addTearDown(container.dispose);

      final controller = container.read(bookingControllerProvider.notifier);
      final realtime = container.read(realtimeServiceProvider);
      controller.setPickup('Current location');
      controller.setDestination('City Center');

      await controller.confirmBooking();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      var state = container.read(bookingControllerProvider);
      expect(state.status, BookingStatus.driverAssigned);

      realtime.simulateDriverCancel(state.rideId!);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      state = container.read(bookingControllerProvider);
      expect(state.status, BookingStatus.driverCancelled);
      expect(state.driver, isNull);
      expect(state.driverCancelledReason, isNotNull);
    });

    test('Driver location updates stop arriving triggers stale indicator',
        () async {
      final container = _createTestContainer(
        staleThreshold: const Duration(milliseconds: 80),
        assignDelay: const Duration(milliseconds: 20),
        arrivingDelay: const Duration(seconds: 5),
        locationInterval: const Duration(milliseconds: 30),
      );
      addTearDown(container.dispose);

      final controller = container.read(bookingControllerProvider.notifier);
      final realtime = container.read(realtimeServiceProvider);
      controller.setPickup('Current location');
      controller.setDestination('City Center');

      await controller.confirmBooking();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      realtime.pauseLocationUpdates();
      await Future<void>.delayed(const Duration(milliseconds: 140));

      var state = container.read(bookingControllerProvider);
      expect(state.isDriverLocationStale, isTrue);

      realtime.resumeLocationUpdates();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      state = container.read(bookingControllerProvider);
      expect(state.isDriverLocationStale, isFalse);
    });

    test('App moves to background and returns reconciles ride state',
        () async {
      final container = _createTestContainer(
        assignDelay: const Duration(seconds: 5),
      );
      addTearDown(container.dispose);

      final engine = container.read(mockBackendEngineProvider);
      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Current location');
      controller.setDestination('City Center');
      await controller.confirmBooking();

      final rideId = container.read(bookingControllerProvider).rideId!;
      // Backend advances while app was backgrounded
      engine.updateRideFromRealtime(
        rideId: rideId,
        status: BookingStatus.inProgress,
        driver: MockBackendEngine.defaultDriver,
        routeProgress: 0.65,
      );

      await controller.onAppResumed();
      final state = container.read(bookingControllerProvider);
      expect(state.status, BookingStatus.inProgress);
      expect(state.routeProgress, 0.65);
    });

    test('API returns unexpected response is handled gracefully', () async {
      final container = _createTestContainer();
      addTearDown(container.dispose);

      final engine = container.read(mockBackendEngineProvider);
      engine.forceUnexpectedResponse = true;

      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Current location');
      controller.setDestination('City Center');
      await controller.estimateFare();

      final state = container.read(bookingControllerProvider);
      expect(state.errorMessage, isNotNull);
      expect(state.isEstimating, isFalse);
    });

    test('Customer attempts to cancel an already completed ride is rejected',
        () async {
      final container = _createTestContainer(
        assignDelay: const Duration(milliseconds: 20),
        arrivingDelay: const Duration(milliseconds: 20),
        startRideDelay: const Duration(milliseconds: 20),
        completeRideDelay: const Duration(milliseconds: 30),
      );
      addTearDown(container.dispose);

      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Current location');
      controller.setDestination('City Center');
      await controller.confirmBooking();

      await Future<void>.delayed(const Duration(milliseconds: 160));
      final stateBefore = container.read(bookingControllerProvider);
      expect(stateBefore.status, BookingStatus.completed);

      final cancelled = await controller.cancelRide();
      expect(cancelled, isFalse);

      final stateAfter = container.read(bookingControllerProvider);
      expect(stateAfter.status, BookingStatus.completed);
      expect(stateAfter.errorMessage, contains('already completed'));

      // Also verify backend rejects direct POST /api/rides/{id}/cancel with 409
      final repo = container.read(bookingRepositoryProvider);
      expect(
        () => repo.cancelRide(stateBefore.rideId!),
        throwsA(isA<RideConflictException>()),
      );
    });

    test('Realtime connectivity probe detects internet loss during booking',
        () async {
      var probeOnline = true;
      final realtimeConnectivity = RealtimeConnectivityService(
        initialOnline: true,
        startPolling: false,
        probe: () async => probeOnline,
      );
      final engine = MockBackendEngine();

      final container = ProviderContainer(
        overrides: [
          mockBackendEngineProvider.overrideWithValue(engine),
          connectivityServiceProvider.overrideWithValue(realtimeConnectivity),
          apiClientProvider.overrideWith((ref) {
            final auth = ref.watch(authServiceProvider);
            return ApiClient(
              authService: auth,
              retryDelay: Duration.zero,
              mockInterceptor: MockBackendInterceptor(
                engine: engine,
                connectivityService: realtimeConnectivity,
                authService: auth,
                simulatedDelay: Duration.zero,
              ),
            );
          }),
          realtimeServiceProvider.overrideWith((ref) {
            final service = SimulatedWebSocketService(
              backendEngine: engine,
              connectivityService: realtimeConnectivity,
              assignDelay: const Duration(milliseconds: 30),
              arrivingDelay: const Duration(milliseconds: 30),
              startRideDelay: const Duration(milliseconds: 30),
              completeRideDelay: const Duration(milliseconds: 50),
              locationInterval: const Duration(milliseconds: 25),
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(bookingControllerProvider.notifier);
      controller.setPickup('Current location');
      controller.setDestination('Airport Terminal');

      // Real internet drops right before booking
      probeOnline = false;
      final failed = await controller.confirmBooking();
      expect(failed, isFalse);

      var state = container.read(bookingControllerProvider);
      expect(state.isOnline, isFalse);
      expect(state.errorMessage, contains('No internet connection'));
      expect(state.idempotencyKey, isNotNull);
      expect(engine.createdRideCount, 0);

      // Real internet comes back and user retries
      probeOnline = true;
      final succeeded = await controller.confirmBooking();
      expect(succeeded, isTrue);

      state = container.read(bookingControllerProvider);
      expect(state.isOnline, isTrue);
      expect(state.rideId, isNotNull);
      expect(engine.createdRideCount, 1);
    });
  });
}
