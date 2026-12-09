import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_environment.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/booking/presentation/providers/booking_providers.dart';

class RideBookingApp extends ConsumerStatefulWidget {
  const RideBookingApp({super.key});

  @override
  ConsumerState<RideBookingApp> createState() => _RideBookingAppState();
}

class _RideBookingAppState extends ConsumerState<RideBookingApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(bookingControllerProvider.notifier).onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppEnvironment.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
    );
  }
}
