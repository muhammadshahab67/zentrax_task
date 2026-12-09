import 'package:go_router/go_router.dart';
import '../../features/booking/presentation/screens/booking_screens.dart';

abstract final class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const locations = '/locations';
  static const categories = '/categories';
  static const fare = '/fare';
  static const confirmation = '/confirmation';
  static const searching = '/searching';
  static const driver = '/driver';
  static const tracking = '/tracking';
  static const completed = '/completed';
}

final appRouter = GoRouter(initialLocation: AppRoutes.splash, routes: [
  GoRoute(path: AppRoutes.splash, builder: (_, __) => const SplashScreen()),
  GoRoute(path: AppRoutes.home, builder: (_, __) => const HomeScreen()),
  GoRoute(path: AppRoutes.locations, builder: (_, __) => const LocationSelectionScreen()),
  GoRoute(path: AppRoutes.categories, builder: (_, __) => const RideCategoryScreen()),
  GoRoute(path: AppRoutes.fare, builder: (_, __) => const FareScreen()),
  GoRoute(path: AppRoutes.confirmation, builder: (_, __) => const BookingConfirmationScreen()),
  GoRoute(path: AppRoutes.searching, builder: (_, __) => const SearchingScreen()),
  GoRoute(path: AppRoutes.driver, builder: (_, __) => const DriverDetailsScreen()),
  GoRoute(path: AppRoutes.tracking, builder: (_, __) => const LiveTrackingScreen()),
  GoRoute(path: AppRoutes.completed, builder: (_, __) => const RideCompletionScreen()),
]);
