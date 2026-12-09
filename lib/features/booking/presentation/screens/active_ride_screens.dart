import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/entities/ride.dart';
import '../providers/booking_providers.dart';
import '../widgets/ride_widgets.dart';

class SearchingScreen extends ConsumerWidget {
  const SearchingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);

    ref.listen<BookingStatus>(
      bookingControllerProvider.select((state) => state.status),
      (prev, next) {
        if (!context.mounted) return;
        if (next == BookingStatus.driverAssigned ||
            next == BookingStatus.arriving) {
          context.go(AppRoutes.driver);
        } else if (next == BookingStatus.inProgress) {
          context.go(AppRoutes.tracking);
        } else if (next == BookingStatus.completed) {
          context.go(AppRoutes.completed);
        }
      },
    );

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Finding your driver'),
          actions: [
            WsStatusPill(state: s.wsConnectionState),
            const EdgeCaseSimulatorButton(),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: ResponsiveContainer(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!s.isOnline) ...[
                    OfflineBanner(onRetry: controller.onAppResumed),
                    const SizedBox(height: 14),
                  ],
                  MapPlaceholder(
                    height: 230,
                    nearbyDrivers: s.nearbyDrivers,
                    isOffline: !s.isOnline,
                    badgeText: 'Matching nearby drivers...',
                  ),
                  const SizedBox(height: 32),
                  const SizedBox(
                    height: 54,
                    width: 54,
                    child: CircularProgressIndicator(strokeWidth: 4),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    'Finding your driver',
                    subtitle:
                        'Please wait while we match you with a nearby driver',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${s.pickup}  →  ${s.destination}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (s.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    AppErrorView(message: s.errorMessage!),
                  ],
                  const SizedBox(height: 28),
                  OutlinedButton(
                    onPressed: s.isCancelling
                        ? null
                        : () async {
                            final cancelled = await controller.cancelRide();
                            if (cancelled && context.mounted) {
                              await controller.reset();
                              if (context.mounted) {
                                context.go(AppRoutes.home);
                              }
                            }
                          },
                    child: Text(
                      s.isCancelling ? 'Cancelling...' : 'Cancel booking',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DriverDetailsScreen extends ConsumerWidget {
  const DriverDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);
    final d = s.driver;

    ref.listen<BookingStatus>(
      bookingControllerProvider.select((state) => state.status),
      (prev, next) {
        if (!context.mounted) return;
        if (next == BookingStatus.inProgress) {
          context.go(AppRoutes.tracking);
        } else if (next == BookingStatus.completed) {
          context.go(AppRoutes.completed);
        }
      },
    );

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            s.status == BookingStatus.arriving
                ? 'Driver is arriving'
                : 'Your driver',
          ),
          actions: [
            WsStatusPill(state: s.wsConnectionState),
            const EdgeCaseSimulatorButton(),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: ResponsiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!s.isOnline) ...[
                    OfflineBanner(onRetry: controller.onAppResumed),
                    const SizedBox(height: 12),
                  ],
                  if (s.isDriverLocationStale) ...[
                    StaleLocationWarning(onRefresh: controller.syncActiveRide),
                    const SizedBox(height: 12),
                  ],
                  if (s.status == BookingStatus.driverCancelled) ...[
                    _DriverCancelledCard(
                      reason: s.driverCancelledReason ??
                          'Driver cancelled this ride.',
                      onReSearch: () async {
                        await controller.retrySearchAfterDriverCancel();
                        if (context.mounted) {
                          context.go(AppRoutes.searching);
                        }
                      },
                      onGoHome: () async {
                        await controller.reset();
                        if (context.mounted) {
                          context.go(AppRoutes.home);
                        }
                      },
                    ),
                  ] else ...[
                    MapPlaceholder(
                      height: 240,
                      showRoute: true,
                      driverLocation: s.driverLocation,
                      routeProgress: s.routeProgress,
                      isOffline: !s.isOnline,
                      badgeText: s.status == BookingStatus.arriving
                          ? 'Arriving in ~${s.driverEtaMinutes} min'
                          : 'Driver on the way (${s.driverEtaMinutes} min)',
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.verified, color: AppColors.success),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.status == BookingStatus.arriving
                                ? 'Driver is arriving at pickup'
                                : 'Driver is on the way (${s.driverEtaMinutes} min away)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (d != null)
                      DriverInfoCard(
                        driver: d,
                        onCallPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Calling ${d.name} (${d.phone})...'),
                            ),
                          );
                        },
                      ),
                    const SizedBox(height: 14),
                    InfoTile(
                      icon: Icons.confirmation_number,
                      title: 'Vehicle plate',
                      value: d?.plate ?? 'ABC 123',
                    ),
                    if (s.errorMessage != null) ...[
                      const SizedBox(height: 14),
                      AppErrorView(message: s.errorMessage!),
                    ],
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'View live trip tracking',
                      onPressed: () => context.go(AppRoutes.tracking),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: s.isCancelling
                            ? null
                            : () async {
                                final ok = await controller.cancelRide();
                                if (ok && context.mounted) {
                                  await controller.reset();
                                  if (context.mounted) {
                                    context.go(AppRoutes.home);
                                  }
                                }
                              },
                        child: Text(
                          s.isCancelling ? 'Cancelling...' : 'Cancel ride',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LiveTrackingScreen extends ConsumerWidget {
  const LiveTrackingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);

    ref.listen<BookingStatus>(
      bookingControllerProvider.select((state) => state.status),
      (prev, next) {
        if (!context.mounted) return;
        if (next == BookingStatus.completed) {
          context.go(AppRoutes.completed);
        }
      },
    );

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(s.status.label),
          actions: [
            WsStatusPill(state: s.wsConnectionState),
            const EdgeCaseSimulatorButton(),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: ResponsiveContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!s.isOnline) ...[
                    OfflineBanner(onRetry: controller.onAppResumed),
                    const SizedBox(height: 12),
                  ],
                  if (s.isDriverLocationStale) ...[
                    StaleLocationWarning(onRefresh: controller.syncActiveRide),
                    const SizedBox(height: 12),
                  ],
                  if (s.status == BookingStatus.driverCancelled)
                    _DriverCancelledCard(
                      reason: s.driverCancelledReason ??
                          'Driver cancelled this trip.',
                      onReSearch: () async {
                        await controller.retrySearchAfterDriverCancel();
                        if (context.mounted) {
                          context.go(AppRoutes.searching);
                        }
                      },
                      onGoHome: () async {
                        await controller.reset();
                        if (context.mounted) {
                          context.go(AppRoutes.home);
                        }
                      },
                    )
                  else ...[
                    MapPlaceholder(
                      height: 300,
                      showRoute: true,
                      driverLocation: s.driverLocation,
                      routeProgress: s.routeProgress,
                      isOffline: !s.isOnline,
                      badgeText:
                          '${(s.routeProgress * 100).round()}% · ${s.status.label}',
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.navigation, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.status == BookingStatus.inProgress
                                ? 'On your way to ${s.destination}'
                                : s.status.label,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: InfoTile(
                            icon: Icons.route,
                            title: 'Distance',
                            value: '${s.distanceKm.toStringAsFixed(1)} km',
                          ),
                        ),
                        Expanded(
                          child: InfoTile(
                            icon: Icons.schedule,
                            title: 'ETA',
                            value: '${s.eta} min',
                          ),
                        ),
                      ],
                    ),
                    if (s.errorMessage != null) ...[
                      const SizedBox(height: 14),
                      AppErrorView(message: s.errorMessage!),
                    ],
                    const SizedBox(height: 20),
                    if (s.status.canCancel)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: s.isCancelling
                              ? null
                              : () async {
                                  final ok = await controller.cancelRide();
                                  if (ok && context.mounted) {
                                    await controller.reset();
                                    if (context.mounted) {
                                      context.go(AppRoutes.home);
                                    }
                                  }
                                },
                          child: Text(
                            s.isCancelling ? 'Cancelling...' : 'Cancel ride',
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RideCompletionScreen extends ConsumerWidget {
  const RideCompletionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            child: ResponsiveContainer(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 24),
                  Container(
                    width: 86,
                    height: 86,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE4F7EF),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: AppColors.success,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Ride completed!',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 7),
                  Text('Thank you for riding with ${s.selectedCategory?.name ?? 'RideNow'}'),
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'TOTAL FARE',
                            style: TextStyle(
                              color: AppColors.secondaryText,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '\$${s.fare.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                          const Divider(height: 28),
                          InfoTile(
                            icon: Icons.route,
                            title: 'Distance',
                            value: '${s.distanceKm.toStringAsFixed(1)} km',
                          ),
                          const SizedBox(height: 16),
                          InfoTile(
                            icon: Icons.schedule,
                            title: 'Duration',
                            value: '${s.durationMin} minutes',
                          ),
                          const SizedBox(height: 16),
                          const InfoTile(
                            icon: Icons.payments,
                            title: 'Payment',
                            value: 'Cash',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: 'Back to home',
                    onPressed: () async {
                      await controller.reset();
                      if (context.mounted) {
                        context.go(AppRoutes.home);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DriverCancelledCard extends StatelessWidget {
  const _DriverCancelledCard({
    required this.reason,
    required this.onReSearch,
    required this.onGoHome,
  });

  final String reason;
  final VoidCallback onReSearch;
  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cancel_outlined, color: AppColors.danger, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Driver cancelled the ride',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(reason, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Search for another driver',
              onPressed: onReSearch,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onGoHome,
                child: const Text('Back to home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
