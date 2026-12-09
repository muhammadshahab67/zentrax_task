import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ride_booking_app/app.dart';
import 'package:ride_booking_app/core/network/api_client.dart';
import 'package:ride_booking_app/features/booking/data/mock/mock_backend_engine.dart';
import 'package:ride_booking_app/features/booking/data/mock/mock_backend_interceptor.dart';
import 'package:ride_booking_app/features/booking/presentation/providers/booking_dependencies.dart';
import 'package:ride_booking_app/features/booking/services/connectivity_service.dart';
import 'package:ride_booking_app/features/booking/services/realtime_service.dart';

void main() {
  testWidgets('Full ride booking flow from Splash to Home and Locations',
      (WidgetTester tester) async {
    final engine = MockBackendEngine();
    final connectivity = SimulatedConnectivityService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockBackendEngineProvider.overrideWithValue(engine),
          connectivityServiceProvider.overrideWithValue(connectivity),
          apiClientProvider.overrideWith((ref) {
            final auth = ref.watch(authServiceProvider);
            final connectivity = ref.watch(connectivityServiceProvider);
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
              connectivityService: ref.watch(connectivityServiceProvider),
              assignDelay: const Duration(milliseconds: 50),
              arrivingDelay: const Duration(milliseconds: 50),
              startRideDelay: const Duration(milliseconds: 50),
              completeRideDelay: const Duration(milliseconds: 80),
              locationInterval: const Duration(milliseconds: 40),
            );
            ref.onDispose(service.dispose);
            return service;
          }),
        ],
        child: const RideBookingApp(),
      ),
    );

    // Splash screen
    expect(find.text('RideNow'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    // Home screen
    expect(find.text('Where would you like to go?'), findsOneWidget);
    expect(find.text('Book a ride'), findsOneWidget);

    await tester.ensureVisible(find.text('Book a ride'));
    await tester.tap(find.text('Book a ride'));
    await tester.pumpAndSettle();

    // Location selection screen
    expect(find.text('Choose locations'), findsOneWidget);
    await tester.ensureVisible(find.text('City Center'));
    await tester.tap(find.text('City Center'));
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Ride category screen
    expect(find.text('Choose your ride'), findsOneWidget);
    await tester.ensureVisible(find.textContaining('Continue'));
    await tester.tap(find.textContaining('Continue'));
    await tester.pumpAndSettle();

    // Fare estimate screen
    expect(find.text('Fare estimate'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Review booking'));
    expect(find.text('Review booking'), findsOneWidget);
    await tester.tap(find.text('Review booking'));
    await tester.pumpAndSettle();

    // Booking confirmation screen
    expect(find.text('Confirm your ride'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm booking'));
    await tester.tap(find.text('Confirm booking'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // Wait for simulated WebSocket lifecycle to complete
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Ride completed!'), findsOneWidget);
  });
}
