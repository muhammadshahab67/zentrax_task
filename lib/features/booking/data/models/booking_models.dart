import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/ride.dart';

Map<String, dynamic> _asMap(Object? raw, String context) {
  if (raw is Map<String, dynamic>) return raw;
  throw UnexpectedResponseException('Expected JSON object for $context.');
}

String _reqString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw UnexpectedResponseException('Missing or invalid string field "$key".');
}

double _reqDouble(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num) return value.toDouble();
  throw UnexpectedResponseException('Missing or invalid number field "$key".');
}

int _reqInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw UnexpectedResponseException('Missing or invalid integer field "$key".');
}

class LatLngPointModel extends LatLngPoint {
  const LatLngPointModel({
    required super.lat,
    required super.lng,
    super.heading,
  });

  factory LatLngPointModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'LatLngPoint');
    return LatLngPointModel(
      lat: _reqDouble(json, 'lat'),
      lng: _reqDouble(json, 'lng'),
      heading: (json['heading'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'heading': heading,
      };
}

class RideCategoryModel extends RideCategory {
  const RideCategoryModel({
    required super.id,
    required super.name,
    required super.subtitle,
    required super.price,
    required super.eta,
    required super.icon,
    required super.capacity,
  });

  factory RideCategoryModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'RideCategory');
    return RideCategoryModel(
      id: _reqString(json, 'id'),
      name: _reqString(json, 'name'),
      subtitle: _reqString(json, 'subtitle'),
      price: _reqDouble(json, 'price'),
      eta: _reqInt(json, 'eta'),
      icon: _reqString(json, 'icon'),
      capacity: _reqInt(json, 'capacity'),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'price': price,
        'eta': eta,
        'icon': icon,
        'capacity': capacity,
      };
}

class DriverModel extends Driver {
  const DriverModel({
    required super.id,
    required super.name,
    required super.vehicle,
    required super.plate,
    required super.rating,
    required super.phone,
    super.location,
  });

  factory DriverModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'Driver');
    return DriverModel(
      id: _reqString(json, 'id'),
      name: _reqString(json, 'name'),
      vehicle: _reqString(json, 'vehicle'),
      plate: _reqString(json, 'plate'),
      rating: _reqDouble(json, 'rating'),
      phone: _reqString(json, 'phone'),
      location: json['location'] != null
          ? LatLngPointModel.fromJson(json['location'])
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'vehicle': vehicle,
        'plate': plate,
        'rating': rating,
        'phone': phone,
        if (location != null)
          'location': LatLngPointModel(
            lat: location!.lat,
            lng: location!.lng,
            heading: location!.heading,
          ).toJson(),
      };
}

class NearbyDriverModel extends NearbyDriver {
  const NearbyDriverModel({
    required super.id,
    required super.name,
    required super.categoryId,
    required super.etaMinutes,
    required super.location,
  });

  factory NearbyDriverModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'NearbyDriver');
    return NearbyDriverModel(
      id: _reqString(json, 'id'),
      name: _reqString(json, 'name'),
      categoryId: _reqString(json, 'categoryId'),
      etaMinutes: _reqInt(json, 'etaMinutes'),
      location: LatLngPointModel.fromJson(json['location']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'categoryId': categoryId,
        'etaMinutes': etaMinutes,
        'location': LatLngPointModel(
          lat: location.lat,
          lng: location.lng,
          heading: location.heading,
        ).toJson(),
      };
}

class FareEstimateRequest {
  const FareEstimateRequest({
    required this.pickup,
    required this.destination,
    required this.categoryId,
  });

  final String pickup;
  final String destination;
  final String categoryId;

  Map<String, dynamic> toJson() => {
        'pickup': pickup,
        'destination': destination,
        'categoryId': categoryId,
      };
}

class FareEstimateModel extends FareEstimate {
  const FareEstimateModel({
    required super.categoryId,
    required super.currency,
    required super.baseFare,
    required super.distanceFare,
    required super.totalFare,
    required super.distanceKm,
    required super.etaMinutes,
    required super.durationMinutes,
  });

  factory FareEstimateModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'FareEstimate');
    return FareEstimateModel(
      categoryId: _reqString(json, 'categoryId'),
      currency: (json['currency'] as String?) ?? 'USD',
      baseFare: _reqDouble(json, 'baseFare'),
      distanceFare: _reqDouble(json, 'distanceFare'),
      totalFare: _reqDouble(json, 'totalFare'),
      distanceKm: _reqDouble(json, 'distanceKm'),
      etaMinutes: _reqInt(json, 'etaMinutes'),
      durationMinutes: _reqInt(json, 'durationMinutes'),
    );
  }

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        'currency': currency,
        'baseFare': baseFare,
        'distanceFare': distanceFare,
        'totalFare': totalFare,
        'distanceKm': distanceKm,
        'etaMinutes': etaMinutes,
        'durationMinutes': durationMinutes,
      };
}

class CreateRideRequest {
  const CreateRideRequest({
    required this.pickup,
    required this.destination,
    required this.categoryId,
    required this.idempotencyKey,
  });

  final String pickup;
  final String destination;
  final String categoryId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => {
        'pickup': pickup,
        'destination': destination,
        'categoryId': categoryId,
        'idempotencyKey': idempotencyKey,
      };
}

class CancelRideRequest {
  const CancelRideRequest({this.reason});
  final String? reason;

  Map<String, dynamic> toJson() => {
        if (reason != null && reason!.isNotEmpty) 'reason': reason,
      };
}

class RideModel extends Ride {
  const RideModel({
    required super.id,
    required super.pickup,
    required super.destination,
    required super.category,
    required super.fare,
    required super.distanceKm,
    required super.durationMin,
    required super.status,
    super.driver,
    super.driverLocation,
    super.etaMinutes,
    super.routeProgress,
    super.createdAt,
  });

  factory RideModel.fromJson(Object? raw) {
    final json = _asMap(raw, 'Ride');
    final rawStatus = _reqString(json, 'status');
    final BookingStatus parsedStatus;
    try {
      parsedStatus = BookingStatus.fromApi(rawStatus);
    } on FormatException catch (e) {
      throw UnexpectedResponseException(e.message, e);
    }

    return RideModel(
      id: _reqString(json, 'id'),
      pickup: _reqString(json, 'pickup'),
      destination: _reqString(json, 'destination'),
      category: RideCategoryModel.fromJson(json['category']),
      fare: _reqDouble(json, 'fare'),
      distanceKm: _reqDouble(json, 'distanceKm'),
      durationMin: _reqInt(json, 'durationMin'),
      status: parsedStatus,
      driver: json['driver'] != null ? DriverModel.fromJson(json['driver']) : null,
      driverLocation: json['driverLocation'] != null
          ? LatLngPointModel.fromJson(json['driverLocation'])
          : null,
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 4,
      routeProgress: (json['routeProgress'] as num?)?.toDouble() ?? 0,
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pickup': pickup,
        'destination': destination,
        'category': RideCategoryModel(
          id: category.id,
          name: category.name,
          subtitle: category.subtitle,
          price: category.price,
          eta: category.eta,
          icon: category.icon,
          capacity: category.capacity,
        ).toJson(),
        'fare': fare,
        'distanceKm': distanceKm,
        'durationMin': durationMin,
        'status': status.toApi(),
        if (driver != null)
          'driver': DriverModel(
            id: driver!.id,
            name: driver!.name,
            vehicle: driver!.vehicle,
            plate: driver!.plate,
            rating: driver!.rating,
            phone: driver!.phone,
            location: driver!.location,
          ).toJson(),
        if (driverLocation != null)
          'driverLocation': LatLngPointModel(
            lat: driverLocation!.lat,
            lng: driverLocation!.lng,
            heading: driverLocation!.heading,
          ).toJson(),
        'etaMinutes': etaMinutes,
        'routeProgress': routeProgress,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };
}

class RideRealtimeEventCodec {
  static RideRealtimeEvent fromJson(Object? raw) {
    final json = _asMap(raw, 'WebSocketEvent');
    final type = _reqString(json, 'type');
    final rideId = _reqString(json, 'rideId');
    final timestamp = json['timestamp'] is String
        ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
        : DateTime.now();

    return switch (type) {
      'driver_assigned' => DriverAssignedEvent(
          rideId: rideId,
          timestamp: timestamp,
          driver: DriverModel.fromJson(json['driver']),
          etaMinutes: _reqInt(json, 'etaMinutes'),
        ),
      'driver_location_update' => DriverLocationEvent(
          rideId: rideId,
          timestamp: timestamp,
          location: LatLngPointModel.fromJson(json['location']),
          etaMinutes: _reqInt(json, 'etaMinutes'),
          routeProgress: _reqDouble(json, 'routeProgress'),
        ),
      'ride_status_update' => RideStatusChangedEvent(
          rideId: rideId,
          timestamp: timestamp,
          status: _parseStatus(_reqString(json, 'status')),
          message: json['message'] as String?,
        ),
      'driver_cancelled' => DriverCancelledEvent(
          rideId: rideId,
          timestamp: timestamp,
          reason: (json['reason'] as String?) ??
              'Your driver had to cancel this trip.',
        ),
      'ride_completed' => RideCompletedEvent(
          rideId: rideId,
          timestamp: timestamp,
          finalFare: _reqDouble(json, 'finalFare'),
          distanceKm: _reqDouble(json, 'distanceKm'),
          durationMin: _reqInt(json, 'durationMin'),
        ),
      _ => throw UnexpectedResponseException('Unknown WebSocket event "$type".'),
    };
  }

  static BookingStatus _parseStatus(String raw) {
    try {
      return BookingStatus.fromApi(raw);
    } on FormatException catch (e) {
      throw UnexpectedResponseException(e.message, e);
    }
  }
}
