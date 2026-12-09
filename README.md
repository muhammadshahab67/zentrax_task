RideNow - Flutter Ride Booking Application

A responsive ride-booking Flutter application built with Riverpod 3, GoRouter, Dio, and a layered Clean Architecture (Presentation, Domain, Data, Services), featuring REST API integration (with an in-memory mock backend), simulated WebSocket real-time updates, real-time internet connectivity probing, and reliability/edge-case handling.


1. SETUP INSTRUCTIONS

Prerequisites:
- Flutter SDK (stable channel with Dart 3.6+)
- An IDE (VS Code or Android Studio) and a target runtime (Android Emulator, iOS Simulator, Chrome, or Windows/macOS/Linux desktop)

Install Dependencies:
  flutter pub get

Run the Application (default mock-backend configuration):
  flutter run

Environment Configuration:
AppEnvironment (lib/core/config/app_environment.dart) reads compile-time --dart-define values with safe defaults:
  flutter run --dart-define=APP_NAME=RideNow --dart-define=API_BASE_URL=https://api.ridenow.example.com --dart-define=WS_BASE_URL=wss://ws.ridenow.example.com --dart-define=USE_MOCK_BACKEND=true

Supported environment variables:
- APP_NAME (default: RideNow)
- API_BASE_URL (default: https://api.ridenow.example.com)
- WS_BASE_URL (default: wss://ws.ridenow.example.com)
- USE_MOCK_BACKEND (default: true; set to false to disable MockBackendInterceptor and route requests to API_BASE_URL)

Static Analysis:
  flutter analyze


2. ARCHITECTURE EXPLANATION

The project separates UI, business logic, data serialization, and infrastructure services into four clear layers, wired together via Riverpod dependency injection (lib/features/booking/presentation/providers/booking_dependencies.dart).

Folder Structure:
- lib/main.dart: ProviderScope entry point
- lib/app.dart: MaterialApp.router and AppLifecycleState observer
- lib/core/config/app_environment.dart: Compile-time environment configuration
- lib/core/errors/app_exception.dart: Typed domain and network exceptions
- lib/core/network/api_client.dart: Dio client, AuthInterceptor, RetryInterceptor
- lib/core/router/app_router.dart: GoRouter routes for all 10 screens
- lib/core/theme/app_colors.dart and app_theme.dart: Design system and Material 3 theme
- lib/core/widgets/app_widgets.dart: ResponsiveContainer, MapPlaceholder, StateViews
- lib/features/booking/domain/entities/ride.dart: Ride, Driver, FareEstimate, BookingStatus, RideRealtimeEvent
- lib/features/booking/domain/repositories/booking_repository.dart: Repository contract
- lib/features/booking/domain/usecases/: GetRideCategories, GetNearbyDrivers, EstimateRide, CreateRide, GetRideDetails, CancelRide
- lib/features/booking/data/models/booking_models.dart: Strict JSON fromJson/toJson and WebSocket codec
- lib/features/booking/data/mock/mock_backend_engine.dart: Stateful in-memory REST backend
- lib/features/booking/data/mock/mock_backend_interceptor.dart: Dio interceptor routing requests to MockBackendEngine
- lib/features/booking/data/repositories/api_booking_repository.dart: REST repository implementation
- lib/features/booking/services/auth_service.dart: Token-based auth and refresh (MockAuthService)
- lib/features/booking/services/connectivity_service.dart: Real-time internet probe and simulation override
- lib/features/booking/services/realtime_service.dart: WebSocket simulation (SimulatedWebSocketService)
- lib/features/booking/presentation/controllers/: BookingState and BookingController
- lib/features/booking/presentation/providers/: Dependency injection and controller providers
- lib/features/booking/presentation/screens/: setup_screens.dart and active_ride_screens.dart
- lib/features/booking/presentation/widgets/ride_widgets.dart: LocationSummary, RideCategoryCard, EdgeCaseSimulatorButton

Key Architectural Decisions:
- State Management (Riverpod 3): BookingController (Notifier<BookingState>) owns all booking workflows, state transitions, idempotency keys, watchdog timers, and WebSocket subscriptions. Widgets remain purely declarative.
- Navigation and Back-Button Safety: GoRouter manages the 10-screen flow (/, /home, /locations, /categories, /fare, /confirmation, /searching, /driver, /tracking, /completed). Critical active-ride screens use PopScope(canPop: false) to prevent leaving orphaned bookings.
- Duplicate and Inconsistent State Prevention:
  * BookingController.confirmBooking() sets isBookingInFlight = true synchronously before any await, blocking concurrent or rapid button taps.
  * Each booking intent generates a single Idempotency-Key preserved across offline/error retries so POST /api/rides never creates duplicate rides.
  * BookingStatus enforces valid lifecycle transitions (canCancel, isActiveRide, isTerminal).
  * RideBookingApp (WidgetsBindingObserver) calls onAppResumed() on foreground return to reconcile authoritative state via GET /api/rides/{id}.


3. API INTEGRATION AND MOCK BACKEND IMPLEMENTATION

REST Endpoints (ApiBookingRepository):
All requests flow through ApiClient (Dio) with AuthInterceptor (attaches Authorization: Bearer <token> and refreshes on HTTP 401) and RetryInterceptor (retries transient timeouts and 5xx responses for GET, /estimate, and idempotent requests).

- GET /api/drivers/nearby: Find nearby drivers. Query parameters: lat, lng. Returns List<NearbyDriver>.
- POST /api/rides/estimate: Calculate fare and ETA. Body: FareEstimateRequest (pickup, destination, categoryId).
- POST /api/rides: Create ride request. Body: CreateRideRequest plus Idempotency-Key header for deduplication.
- GET /api/rides/{id}: Retrieve ride details. Used for background/foreground and reconnect state sync.
- POST /api/rides/{id}/cancel: Cancel ride. Returns HTTP 409 Conflict if the ride is already completed.

Mock Backend and Error Handling:
- MockBackendInterceptor + MockBackendEngine: Simulates HTTP status codes (200, 201, 400, 401, 404, 409, 503), network latency, idempotency deduplication, and fault injection (forceUnexpectedResponse, forceTimeoutOnce, forceServerErrorOnce).
- Strict Model Validation: booking_models.dart validates required JSON fields and types, throwing UnexpectedResponseException on malformed payloads.
- Real-Time Internet Connectivity: RealtimeConnectivityService runs periodic network probes (Socket.connect to 1.1.1.1:53 with InternetAddress.lookup('google.com') fallback) and on-demand checks (checkNow()) before API calls.

WebSocket Real-Time Simulation (SimulatedWebSocketService):
Simulates WebSocket JSON frames encoded and decoded through RideRealtimeEventCodec:
- driver_assigned: Transitions to BookingStatus.driverAssigned
- driver_location_update: Updates live driver coordinates, ETA, and route progress (monitored by a stale-location watchdog timer)
- ride_status_update: Transitions through arriving and inProgress
- driver_cancelled: Transitions to BookingStatus.driverCancelled with recovery actions
- ride_completed: Transitions to BookingStatus.completed with final fare summary

Use the tune icon (EdgeCaseSimulatorButton) in the app bar to test offline mode, real-time internet checks, driver cancellation, paused location updates, unexpected API responses, and app-resume sync interactively.


4. AUTOMATED TESTS

Run the full test suite:
  flutter test

Test Coverage (11 Tests):
1. test/widget_test.dart (1 widget test):
   - End-to-end UI flow from SplashScreen -> HomeScreen -> LocationSelectionScreen -> RideCategoryScreen -> FareScreen -> BookingConfirmationScreen -> simulated WebSocket completion on RideCompletionScreen.

2. test/booking_reliability_test.dart (10 unit/integration tests):
   - All 5 REST endpoints (getNearbyDrivers, estimateRide, createRide, getRideDetails, cancelRide).
   - Rapid multi-tap booking prevention and backend Idempotency-Key deduplication.
   - Internet loss during booking (draft and idempotencyKey preservation plus safe retry).
   - Real-time connectivity probe detecting internet loss right before booking.
   - Full WebSocket lifecycle (searching -> driverAssigned -> arriving -> inProgress -> completed).
   - Driver cancellation after accepting a ride.
   - Stale driver location detection when updates stop arriving and recovery when updates resume.
   - App background/foreground resume state reconciliation via GET /api/rides/{id}.
   - Graceful handling of unexpected or malformed API responses.
   - Rejection of cancelling an already completed ride (local guard and HTTP 409 Conflict).


5. KNOWN LIMITATIONS AND FUTURE IMPROVEMENTS

Known Limitations:
- Simulated Map and GPS: MapPlaceholder uses a custom-painted canvas rather than a live map SDK (such as Google Maps or Mapbox) or device GPS (geolocator).
- Mock Backend and Simulated WebSocket: MockBackendEngine and SimulatedWebSocketService run in-memory; switching USE_MOCK_BACKEND=false requires a live REST server and replacing SimulatedWebSocketService with a web_socket_channel implementation.
- No Persistent Local Storage: Active ride IDs and auth tokens are held in memory only; terminating the app process completely does not persist an active session across cold restarts.
- Placeholder Actions: Calling the driver triggers a UI snackbar rather than a native phone dialer intent, and payment is limited to a static Cash option.

#   z e n t r a x _ t a s k  
 