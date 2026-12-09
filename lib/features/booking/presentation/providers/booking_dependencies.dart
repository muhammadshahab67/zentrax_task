import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/app_environment.dart';
import '../../../../core/network/api_client.dart';
import '../../data/mock/mock_backend_engine.dart';
import '../../data/mock/mock_backend_interceptor.dart';
import '../../data/repositories/api_booking_repository.dart';
import '../../domain/repositories/booking_repository.dart';
import '../../domain/usecases/booking_usecases.dart';
import '../../domain/usecases/get_ride_categories.dart';
import '../../services/auth_service.dart';
import '../../services/connectivity_service.dart';
import '../../services/realtime_service.dart';

/// Composition root for booking feature dependencies.
final authServiceProvider = Provider<AuthService>((ref) => MockAuthService());

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = RealtimeConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});

final mockBackendEngineProvider =
    Provider<MockBackendEngine>((ref) => MockBackendEngine());

final locationStaleThresholdProvider =
    Provider<Duration>((ref) => AppEnvironment.locationStaleThreshold);

final apiClientProvider = Provider<ApiClient>((ref) {
  final auth = ref.watch(authServiceProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final engine = ref.watch(mockBackendEngineProvider);

  return ApiClient(
    authService: auth,
    mockInterceptor: AppEnvironment.useMockBackend
        ? MockBackendInterceptor(
            engine: engine,
            connectivityService: connectivity,
            authService: auth,
          )
        : null,
  );
});

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => ApiBookingRepository(ref.watch(apiClientProvider)),
);

final realtimeServiceProvider = Provider<RideRealtimeService>((ref) {
  final service = SimulatedWebSocketService(
    backendEngine: ref.watch(mockBackendEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

final getRideCategoriesProvider = Provider<GetRideCategories>(
  (ref) => GetRideCategories(ref.watch(bookingRepositoryProvider)),
);

final getNearbyDriversProvider = Provider<GetNearbyDrivers>(
  (ref) => GetNearbyDrivers(ref.watch(bookingRepositoryProvider)),
);

final estimateRideProvider = Provider<EstimateRide>(
  (ref) => EstimateRide(ref.watch(bookingRepositoryProvider)),
);

final createRideProvider = Provider<CreateRide>(
  (ref) => CreateRide(ref.watch(bookingRepositoryProvider)),
);

final getRideDetailsProvider = Provider<GetRideDetails>(
  (ref) => GetRideDetails(ref.watch(bookingRepositoryProvider)),
);

final cancelRideProvider = Provider<CancelRide>(
  (ref) => CancelRide(ref.watch(bookingRepositoryProvider)),
);
