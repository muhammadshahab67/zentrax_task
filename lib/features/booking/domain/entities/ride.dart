enum BookingStatus {
  initial,
  selecting,
  estimated,
  confirming,
  requested,
  searching,
  driverAssigned,
  arriving,
  inProgress,
  completed,
  cancelled,
  driverCancelled,
  error;

  bool get isActiveRide => switch (this) {
        confirming ||
        requested ||
        searching ||
        driverAssigned ||
        arriving ||
        inProgress =>
          true,
        _ => false,
      };

  bool get canCancel => switch (this) {
        requested ||
        searching ||
        driverAssigned ||
        arriving ||
        inProgress =>
          true,
        _ => false,
      };

  bool get isTerminal => switch (this) {
        completed || cancelled || driverCancelled => true,
        _ => false,
      };

  String get label => switch (this) {
        initial => 'Ready',
        selecting => 'Selecting route',
        estimated => 'Fare estimated',
        confirming => 'Confirming booking',
        requested => 'Ride requested',
        searching => 'Searching for driver',
        driverAssigned => 'Driver assigned',
        arriving => 'Driver arriving',
        inProgress => 'Ride in progress',
        completed => 'Ride completed',
        cancelled => 'Ride cancelled',
        driverCancelled => 'Driver cancelled',
        error => 'Error',
      };

  static BookingStatus fromApi(String raw) => switch (raw.toLowerCase()) {
        'requested' => BookingStatus.requested,
        'searching' => BookingStatus.searching,
        'driver_assigned' || 'driverassigned' => BookingStatus.driverAssigned,
        'arriving' || 'driver_arriving' => BookingStatus.arriving,
        'in_progress' || 'inprogress' || 'started' => BookingStatus.inProgress,
        'completed' => BookingStatus.completed,
        'cancelled' => BookingStatus.cancelled,
        'cancelled_by_driver' || 'driver_cancelled' => BookingStatus.driverCancelled,
        _ => throw FormatException('Unknown ride status: $raw'),
      };

  String toApi() => switch (this) {
        driverAssigned => 'driver_assigned',
        inProgress => 'in_progress',
        driverCancelled => 'cancelled_by_driver',
        _ => name,
      };
}

class LatLngPoint {
  const LatLngPoint({
    required this.lat,
    required this.lng,
    this.heading = 0,
  });

  final double lat;
  final double lng;
  final double heading;
}

class RideCategory {
  const RideCategory({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.price,
    required this.eta,
    required this.icon,
    required this.capacity,
  });

  final String id;
  final String name;
  final String subtitle;
  final double price;
  final int eta;
  final String icon;
  final int capacity;
}

class Driver {
  const Driver({
    required this.id,
    required this.name,
    required this.vehicle,
    required this.plate,
    required this.rating,
    required this.phone,
    this.location,
  });

  final String id;
  final String name;
  final String vehicle;
  final String plate;
  final double rating;
  final String phone;
  final LatLngPoint? location;
}

class NearbyDriver {
  const NearbyDriver({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.etaMinutes,
    required this.location,
  });

  final String id;
  final String name;
  final String categoryId;
  final int etaMinutes;
  final LatLngPoint location;
}

class FareEstimate {
  const FareEstimate({
    required this.categoryId,
    required this.currency,
    required this.baseFare,
    required this.distanceFare,
    required this.totalFare,
    required this.distanceKm,
    required this.etaMinutes,
    required this.durationMinutes,
  });

  final String categoryId;
  final String currency;
  final double baseFare;
  final double distanceFare;
  final double totalFare;
  final double distanceKm;
  final int etaMinutes;
  final int durationMinutes;
}

class Ride {
  const Ride({
    required this.id,
    required this.pickup,
    required this.destination,
    required this.category,
    required this.fare,
    required this.distanceKm,
    required this.durationMin,
    required this.status,
    this.driver,
    this.driverLocation,
    this.etaMinutes = 4,
    this.routeProgress = 0,
    this.createdAt,
  });

  final String id;
  final String pickup;
  final String destination;
  final RideCategory category;
  final double fare;
  final double distanceKm;
  final int durationMin;
  final BookingStatus status;
  final Driver? driver;
  final LatLngPoint? driverLocation;
  final int etaMinutes;
  final double routeProgress;
  final DateTime? createdAt;

  Ride copyWith({
    String? id,
    String? pickup,
    String? destination,
    RideCategory? category,
    double? fare,
    double? distanceKm,
    int? durationMin,
    BookingStatus? status,
    Driver? driver,
    LatLngPoint? driverLocation,
    int? etaMinutes,
    double? routeProgress,
    DateTime? createdAt,
    bool clearDriver = false,
  }) {
    return Ride(
      id: id ?? this.id,
      pickup: pickup ?? this.pickup,
      destination: destination ?? this.destination,
      category: category ?? this.category,
      fare: fare ?? this.fare,
      distanceKm: distanceKm ?? this.distanceKm,
      durationMin: durationMin ?? this.durationMin,
      status: status ?? this.status,
      driver: clearDriver ? null : driver ?? this.driver,
      driverLocation: driverLocation ?? this.driverLocation,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      routeProgress: routeProgress ?? this.routeProgress,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

sealed class RideRealtimeEvent {
  const RideRealtimeEvent({
    required this.rideId,
    required this.timestamp,
  });

  final String rideId;
  final DateTime timestamp;
}

class DriverAssignedEvent extends RideRealtimeEvent {
  const DriverAssignedEvent({
    required super.rideId,
    required super.timestamp,
    required this.driver,
    required this.etaMinutes,
  });

  final Driver driver;
  final int etaMinutes;
}

class DriverLocationEvent extends RideRealtimeEvent {
  const DriverLocationEvent({
    required super.rideId,
    required super.timestamp,
    required this.location,
    required this.etaMinutes,
    required this.routeProgress,
  });

  final LatLngPoint location;
  final int etaMinutes;
  final double routeProgress;
}

class RideStatusChangedEvent extends RideRealtimeEvent {
  const RideStatusChangedEvent({
    required super.rideId,
    required super.timestamp,
    required this.status,
    this.message,
  });

  final BookingStatus status;
  final String? message;
}

class DriverCancelledEvent extends RideRealtimeEvent {
  const DriverCancelledEvent({
    required super.rideId,
    required super.timestamp,
    required this.reason,
  });

  final String reason;
}

class RideCompletedEvent extends RideRealtimeEvent {
  const RideCompletedEvent({
    required super.rideId,
    required super.timestamp,
    required this.finalFare,
    required this.distanceKm,
    required this.durationMin,
  });

  final double finalFare;
  final double distanceKm;
  final int durationMin;
}
