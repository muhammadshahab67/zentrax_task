import '../entities/ride.dart';
import '../repositories/booking_repository.dart';

class GetNearbyDrivers {
  const GetNearbyDrivers(this.repository);
  final BookingRepository repository;

  Future<List<NearbyDriver>> call({required double lat, required double lng}) =>
      repository.getNearbyDrivers(lat: lat, lng: lng);
}

class EstimateRide {
  const EstimateRide(this.repository);
  final BookingRepository repository;

  Future<FareEstimate> call({
    required String pickup,
    required String destination,
    required String categoryId,
  }) =>
      repository.estimateRide(
        pickup: pickup,
        destination: destination,
        categoryId: categoryId,
      );
}

class CreateRide {
  const CreateRide(this.repository);
  final BookingRepository repository;

  Future<Ride> call({
    required String pickup,
    required String destination,
    required String categoryId,
    required String idempotencyKey,
  }) =>
      repository.createRide(
        pickup: pickup,
        destination: destination,
        categoryId: categoryId,
        idempotencyKey: idempotencyKey,
      );
}

class GetRideDetails {
  const GetRideDetails(this.repository);
  final BookingRepository repository;

  Future<Ride> call(String rideId) => repository.getRideDetails(rideId);
}

class CancelRide {
  const CancelRide(this.repository);
  final BookingRepository repository;

  Future<Ride> call(String rideId, {String? reason}) =>
      repository.cancelRide(rideId, reason: reason);
}
