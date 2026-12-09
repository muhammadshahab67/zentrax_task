import '../../domain/entities/ride.dart';
import '../../services/realtime_service.dart';

class BookingState {
  const BookingState({
    this.rideId,
    this.pickup = 'Current location',
    this.destination = '',
    this.categories = const [],
    this.selectedCategory,
    this.fareEstimate,
    this.nearbyDrivers = const [],
    this.activeRide,
    this.driver,
    this.driverLocation,
    this.driverEtaMinutes = 4,
    this.routeProgress = 0,
    this.status = BookingStatus.initial,
    this.isLoadingNearby = false,
    this.isEstimating = false,
    this.isBookingInFlight = false,
    this.isCancelling = false,
    this.isOnline = true,
    this.isDriverLocationStale = false,
    this.lastLocationUpdateAt,
    this.wsConnectionState = WsConnectionState.disconnected,
    this.idempotencyKey,
    this.driverCancelledReason,
    this.errorMessage,
  });

  final String? rideId;
  final String pickup;
  final String destination;
  final List<RideCategory> categories;
  final RideCategory? selectedCategory;
  final FareEstimate? fareEstimate;
  final List<NearbyDriver> nearbyDrivers;
  final Ride? activeRide;
  final Driver? driver;
  final LatLngPoint? driverLocation;
  final int driverEtaMinutes;
  final double routeProgress;
  final BookingStatus status;
  final bool isLoadingNearby;
  final bool isEstimating;
  final bool isBookingInFlight;
  final bool isCancelling;
  final bool isOnline;
  final bool isDriverLocationStale;
  final DateTime? lastLocationUpdateAt;
  final WsConnectionState wsConnectionState;
  final String? idempotencyKey;
  final String? driverCancelledReason;
  final String? errorMessage;

  double get fare =>
      activeRide?.fare ?? fareEstimate?.totalFare ?? selectedCategory?.price ?? 12.50;

  double get distanceKm =>
      activeRide?.distanceKm ?? fareEstimate?.distanceKm ?? 8.4;

  int get durationMin =>
      activeRide?.durationMin ?? fareEstimate?.durationMinutes ?? 22;

  int get eta =>
      status.isActiveRide
          ? driverEtaMinutes
          : (fareEstimate?.etaMinutes ?? selectedCategory?.eta ?? 4);

  bool get hasDestination => destination.trim().isNotEmpty;

  BookingState copyWith({
    String? rideId,
    String? pickup,
    String? destination,
    List<RideCategory>? categories,
    RideCategory? selectedCategory,
    FareEstimate? fareEstimate,
    List<NearbyDriver>? nearbyDrivers,
    Ride? activeRide,
    Driver? driver,
    LatLngPoint? driverLocation,
    int? driverEtaMinutes,
    double? routeProgress,
    BookingStatus? status,
    bool? isLoadingNearby,
    bool? isEstimating,
    bool? isBookingInFlight,
    bool? isCancelling,
    bool? isOnline,
    bool? isDriverLocationStale,
    DateTime? lastLocationUpdateAt,
    WsConnectionState? wsConnectionState,
    String? idempotencyKey,
    String? driverCancelledReason,
    String? errorMessage,
    bool clearRideId = false,
    bool clearEstimate = false,
    bool clearActiveRide = false,
    bool clearDriver = false,
    bool clearDriverLocation = false,
    bool clearIdempotencyKey = false,
    bool clearDriverCancelledReason = false,
    bool clearError = false,
  }) {
    return BookingState(
      rideId: clearRideId ? null : (rideId ?? this.rideId),
      pickup: pickup ?? this.pickup,
      destination: destination ?? this.destination,
      categories: categories ?? this.categories,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      fareEstimate:
          clearEstimate ? null : (fareEstimate ?? this.fareEstimate),
      nearbyDrivers: nearbyDrivers ?? this.nearbyDrivers,
      activeRide: clearActiveRide ? null : (activeRide ?? this.activeRide),
      driver: clearDriver ? null : (driver ?? this.driver),
      driverLocation: clearDriverLocation
          ? null
          : (driverLocation ?? this.driverLocation),
      driverEtaMinutes: driverEtaMinutes ?? this.driverEtaMinutes,
      routeProgress: routeProgress ?? this.routeProgress,
      status: status ?? this.status,
      isLoadingNearby: isLoadingNearby ?? this.isLoadingNearby,
      isEstimating: isEstimating ?? this.isEstimating,
      isBookingInFlight: isBookingInFlight ?? this.isBookingInFlight,
      isCancelling: isCancelling ?? this.isCancelling,
      isOnline: isOnline ?? this.isOnline,
      isDriverLocationStale:
          isDriverLocationStale ?? this.isDriverLocationStale,
      lastLocationUpdateAt: lastLocationUpdateAt ?? this.lastLocationUpdateAt,
      wsConnectionState: wsConnectionState ?? this.wsConnectionState,
      idempotencyKey: clearIdempotencyKey
          ? null
          : (idempotencyKey ?? this.idempotencyKey),
      driverCancelledReason: clearDriverCancelledReason
          ? null
          : (driverCancelledReason ?? this.driverCancelledReason),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
