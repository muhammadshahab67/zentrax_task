import 'package:dio/dio.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/ride.dart';
import '../../domain/repositories/booking_repository.dart';
import '../mock/mock_backend_engine.dart';
import '../models/booking_models.dart';

class ApiBookingRepository implements BookingRepository {
  ApiBookingRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  List<RideCategory> getCategories() => MockBackendEngine.categories;

  @override
  Future<List<NearbyDriver>> getNearbyDrivers({
    required double lat,
    required double lng,
  }) async {
    try {
      final response = await _apiClient.dio.get<Object?>(
        '/api/drivers/nearby',
        queryParameters: {'lat': lat, 'lng': lng},
      );
      final data = response.data;
      if (data is! Map<String, dynamic> || data['drivers'] is! List) {
        throw const UnexpectedResponseException(
          'Expected a JSON object with a "drivers" list.',
        );
      }
      final list = data['drivers'] as List;
      return list.map(NearbyDriverModel.fromJson).toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<FareEstimate> estimateRide({
    required String pickup,
    required String destination,
    required String categoryId,
  }) async {
    try {
      final request = FareEstimateRequest(
        pickup: pickup,
        destination: destination,
        categoryId: categoryId,
      );
      final response = await _apiClient.dio.post<Object?>(
        '/api/rides/estimate',
        data: request.toJson(),
      );
      return FareEstimateModel.fromJson(response.data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Ride> createRide({
    required String pickup,
    required String destination,
    required String categoryId,
    required String idempotencyKey,
  }) async {
    try {
      final request = CreateRideRequest(
        pickup: pickup,
        destination: destination,
        categoryId: categoryId,
        idempotencyKey: idempotencyKey,
      );
      final response = await _apiClient.dio.post<Object?>(
        '/api/rides',
        data: request.toJson(),
        options: Options(headers: {'Idempotency-Key': idempotencyKey}),
      );
      return RideModel.fromJson(response.data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Ride> getRideDetails(String rideId) async {
    try {
      final response = await _apiClient.dio.get<Object?>('/api/rides/$rideId');
      return RideModel.fromJson(response.data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Ride> cancelRide(String rideId, {String? reason}) async {
    try {
      final request = CancelRideRequest(reason: reason);
      final response = await _apiClient.dio.post<Object?>(
        '/api/rides/$rideId/cancel',
        data: request.toJson(),
      );
      return RideModel.fromJson(response.data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}
