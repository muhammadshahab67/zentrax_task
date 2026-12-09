import '../entities/ride.dart';
import '../repositories/booking_repository.dart';

class GetRideCategories {
  const GetRideCategories(this.repository);
  final BookingRepository repository;
  List<RideCategory> call() => repository.getCategories();
}
