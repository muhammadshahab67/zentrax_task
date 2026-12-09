import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/ride.dart';
import '../models/booking_models.dart';

class MockBackendResult {
  const MockBackendResult({required this.statusCode, required this.data});
  final int statusCode;
  final Object? data;
}

/// Stateful in-memory backend simulating the RideNow REST API.
class MockBackendEngine {
  static const List<RideCategoryModel> categories = [
    RideCategoryModel(
      id: 'economy',
      name: 'Economy',
      subtitle: 'Affordable everyday rides',
      price: 12.50,
      eta: 4,
      icon: '🚗',
      capacity: 4,
    ),
    RideCategoryModel(
      id: 'comfort',
      name: 'Comfort',
      subtitle: 'More space, newer cars',
      price: 18.75,
      eta: 6,
      icon: '🚙',
      capacity: 4,
    ),
    RideCategoryModel(
      id: 'premium',
      name: 'Premium',
      subtitle: 'Luxury experience',
      price: 29.00,
      eta: 8,
      icon: '🚘',
      capacity: 4,
    ),
  ];

  static const defaultDriver = DriverModel(
    id: 'drv-101',
    name: 'Ahmed Khan',
    vehicle: 'Toyota Corolla · White',
    plate: 'ABC 123',
    rating: 4.9,
    phone: '+92 300 1234567',
    location: LatLngPointModel(lat: 24.8607, lng: 67.0011, heading: 35),
  );

  static const fallbackDriver = DriverModel(
    id: 'drv-204',
    name: 'Bilal Raza',
    vehicle: 'Honda Civic · Silver',
    plate: 'KHI 842',
    rating: 4.8,
    phone: '+92 321 7654321',
    location: LatLngPointModel(lat: 24.8632, lng: 67.0045, heading: 120),
  );

  final Map<String, RideModel> _rides = {};
  final Map<String, String> _idempotencyToRideId = {};
  int _rideSequence = 1000;

  /// Test / demo fault-injection flags.
  bool forceUnexpectedResponse = false;
  bool forceTimeoutOnce = false;
  bool forceServerErrorOnce = false;

  int get createdRideCount => _rides.length;

  void reset() {
    _rides.clear();
    _idempotencyToRideId.clear();
    _rideSequence = 1000;
    forceUnexpectedResponse = false;
    forceTimeoutOnce = false;
    forceServerErrorOnce = false;
  }

  RideModel? getRideSync(String rideId) => _rides[rideId];

  void updateRideFromRealtime({
    required String rideId,
    BookingStatus? status,
    Driver? driver,
    LatLngPoint? driverLocation,
    int? etaMinutes,
    double? routeProgress,
    double? fare,
    bool clearDriver = false,
  }) {
    final existing = _rides[rideId];
    if (existing == null) return;
    final updated = existing.copyWith(
      status: status,
      driver: driver,
      driverLocation: driverLocation,
      etaMinutes: etaMinutes,
      routeProgress: routeProgress,
      fare: fare,
      clearDriver: clearDriver,
    );
    _rides[rideId] = RideModel(
      id: updated.id,
      pickup: updated.pickup,
      destination: updated.destination,
      category: updated.category,
      fare: updated.fare,
      distanceKm: updated.distanceKm,
      durationMin: updated.durationMin,
      status: updated.status,
      driver: updated.driver,
      driverLocation: updated.driverLocation,
      etaMinutes: updated.etaMinutes,
      routeProgress: updated.routeProgress,
      createdAt: updated.createdAt,
    );
  }

  MockBackendResult handleRequest({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, dynamic>? query,
    String? idempotencyKey,
  }) {
    if (forceUnexpectedResponse) {
      forceUnexpectedResponse = false;
      return const MockBackendResult(
        statusCode: 200,
        data: {'unexpected': 'corrupted_payload', 'missing_fields': true},
      );
    }

    if (forceTimeoutOnce) {
      forceTimeoutOnce = false;
      throw const ApiTimeoutException('Simulated network timeout.');
    }

    if (forceServerErrorOnce) {
      forceServerErrorOnce = false;
      return const MockBackendResult(
        statusCode: 503,
        data: {'message': 'Service temporarily unavailable'},
      );
    }

    if (method == 'GET' && path == '/api/drivers/nearby') {
      final lat = (query?['lat'] as num?)?.toDouble() ?? 24.8607;
      final lng = (query?['lng'] as num?)?.toDouble() ?? 67.0011;
      final drivers = [
        NearbyDriverModel(
          id: 'drv-101',
          name: 'Ahmed Khan',
          categoryId: 'economy',
          etaMinutes: 3,
          location: LatLngPointModel(lat: lat + 0.002, lng: lng - 0.001),
        ),
        NearbyDriverModel(
          id: 'drv-102',
          name: 'Saad Tariq',
          categoryId: 'comfort',
          etaMinutes: 5,
          location: LatLngPointModel(lat: lat - 0.0018, lng: lng + 0.0024),
        ),
        NearbyDriverModel(
          id: 'drv-103',
          name: 'Usman Ali',
          categoryId: 'premium',
          etaMinutes: 7,
          location: LatLngPointModel(lat: lat + 0.0031, lng: lng + 0.0015),
        ),
      ];
      return MockBackendResult(
        statusCode: 200,
        data: {'drivers': drivers.map((e) => e.toJson()).toList()},
      );
    }

    if (method == 'POST' && path == '/api/rides/estimate') {
      final pickup = (body?['pickup'] as String?)?.trim() ?? '';
      final destination = (body?['destination'] as String?)?.trim() ?? '';
      final categoryId = (body?['categoryId'] as String?) ?? 'economy';

      if (pickup.isEmpty || destination.isEmpty) {
        return const MockBackendResult(
          statusCode: 400,
          data: {'message': 'Pickup and destination are required.'},
        );
      }

      final category = categories.firstWhere(
        (c) => c.id == categoryId,
        orElse: () => categories.first,
      );
      final distanceKm = _computeDistance(pickup, destination);
      final durationMin = (distanceKm * 2.6).round().clamp(8, 55);
      final baseFare = switch (category.id) {
        'comfort' => 5.50,
        'premium' => 10.00,
        _ => 3.50,
      };
      final distanceFare =
          double.parse((category.price - baseFare).toStringAsFixed(2));

      final estimate = FareEstimateModel(
        categoryId: category.id,
        currency: 'USD',
        baseFare: baseFare,
        distanceFare: distanceFare,
        totalFare: double.parse((baseFare + distanceFare).toStringAsFixed(2)),
        distanceKm: distanceKm,
        etaMinutes: category.eta,
        durationMinutes: durationMin,
      );

      return MockBackendResult(statusCode: 200, data: estimate.toJson());
    }

    if (method == 'POST' && path == '/api/rides') {
      final pickup = (body?['pickup'] as String?)?.trim() ?? '';
      final destination = (body?['destination'] as String?)?.trim() ?? '';
      final categoryId = (body?['categoryId'] as String?) ?? 'economy';
      final bodyKey = body?['idempotencyKey'] as String?;
      final effectiveKey = idempotencyKey ?? bodyKey;

      if (effectiveKey != null &&
          _idempotencyToRideId.containsKey(effectiveKey)) {
        final existingId = _idempotencyToRideId[effectiveKey]!;
        final existingRide = _rides[existingId]!;
        return MockBackendResult(statusCode: 200, data: existingRide.toJson());
      }

      if (pickup.isEmpty || destination.isEmpty) {
        return const MockBackendResult(
          statusCode: 400,
          data: {'message': 'Pickup and destination cannot be empty.'},
        );
      }

      final category = categories.firstWhere(
        (c) => c.id == categoryId,
        orElse: () => categories.first,
      );
      final rideId = 'ride-${++_rideSequence}';
      final distanceKm = _computeDistance(pickup, destination);
      final durationMin = (distanceKm * 2.6).round().clamp(8, 55);

      final ride = RideModel(
        id: rideId,
        pickup: pickup,
        destination: destination,
        category: category,
        fare: category.price,
        distanceKm: distanceKm,
        durationMin: durationMin,
        status: BookingStatus.searching,
        etaMinutes: category.eta,
        routeProgress: 0,
        createdAt: DateTime.now(),
      );

      _rides[rideId] = ride;
      if (effectiveKey != null && effectiveKey.isNotEmpty) {
        _idempotencyToRideId[effectiveKey] = rideId;
      }

      return MockBackendResult(statusCode: 201, data: ride.toJson());
    }

    final getRideMatch = RegExp(r'^/api/rides/([^/]+)$').firstMatch(path);
    if (method == 'GET' && getRideMatch != null) {
      final rideId = getRideMatch.group(1)!;
      final ride = _rides[rideId];
      if (ride == null) {
        return const MockBackendResult(
          statusCode: 404,
          data: {'message': 'Ride not found.'},
        );
      }
      return MockBackendResult(statusCode: 200, data: ride.toJson());
    }

    final cancelMatch = RegExp(r'^/api/rides/([^/]+)/cancel$').firstMatch(path);
    if (method == 'POST' && cancelMatch != null) {
      final rideId = cancelMatch.group(1)!;
      final ride = _rides[rideId];
      if (ride == null) {
        return const MockBackendResult(
          statusCode: 404,
          data: {'message': 'Ride not found.'},
        );
      }
      if (ride.status == BookingStatus.completed) {
        return const MockBackendResult(
          statusCode: 409,
          data: {
            'code': 'RIDE_ALREADY_COMPLETED',
            'message': 'Completed rides cannot be cancelled.',
          },
        );
      }
      if (ride.status == BookingStatus.cancelled) {
        return MockBackendResult(statusCode: 200, data: ride.toJson());
      }

      final updated = ride.copyWith(status: BookingStatus.cancelled);
      final cancelledModel = RideModel(
        id: updated.id,
        pickup: updated.pickup,
        destination: updated.destination,
        category: updated.category,
        fare: updated.fare,
        distanceKm: updated.distanceKm,
        durationMin: updated.durationMin,
        status: BookingStatus.cancelled,
        driver: updated.driver,
        driverLocation: updated.driverLocation,
        etaMinutes: updated.etaMinutes,
        routeProgress: updated.routeProgress,
        createdAt: updated.createdAt,
      );
      _rides[rideId] = cancelledModel;
      return MockBackendResult(statusCode: 200, data: cancelledModel.toJson());
    }

    return const MockBackendResult(
      statusCode: 404,
      data: {'message': 'Endpoint not found.'},
    );
  }

  double _computeDistance(String pickup, String destination) {
    final seed = (pickup.length + destination.length) % 12;
    return double.parse((5.4 + seed * 0.7).toStringAsFixed(1));
  }
}
