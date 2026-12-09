import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/booking_controller.dart';
import '../controllers/booking_state.dart';

export 'booking_dependencies.dart';
final bookingControllerProvider = NotifierProvider<BookingController, BookingState>(BookingController.new);
