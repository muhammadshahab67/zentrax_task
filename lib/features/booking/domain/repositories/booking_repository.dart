import '../entities/ride.dart';

abstract interface class BookingRepository {
  List<RideCategory> getCategories();

  Future<List<NearbyDriver>> getNearbyDrivers({
    required double lat,
    required double lng,
  });

  Future<FareEstimate> estimateRide({
    required String pickup,
    required String destination,
    required String categoryId,
  });

  Future<Ride> createRide({
    required String pickup,
    required String destination,
    required String categoryId,
    required String idempotencyKey,
  });

  Future<Ride> getRideDetails(String rideId);

  Future<Ride> cancelRide(String rideId, {String? reason});
}
