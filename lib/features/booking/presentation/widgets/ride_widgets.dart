import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/ride.dart';
import '../../services/realtime_service.dart';
import '../providers/booking_providers.dart';

class LocationSummary extends StatelessWidget {
  const LocationSummary({
    super.key,
    required this.pickup,
    required this.destination,
  });

  final String pickup;
  final String destination;

  @override
  Widget build(BuildContext context) {
    final destText =
        destination.trim().isEmpty ? 'Select destination' : destination;
    final hasDest = destination.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.circle, size: 12, color: AppColors.success),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  pickup,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(height: 19, width: 1, color: AppColors.border),
            ),
          ),
          Row(
            children: [
              const Icon(
                Icons.location_on,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  destText,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: hasDest ? AppColors.text : AppColors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RideCategoryCard extends StatelessWidget {
  const RideCategoryCard({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final RideCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(category.icon, style: const TextStyle(fontSize: 30)),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${category.subtitle} · ${category.capacity} seats',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '\$${category.price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                Text(
                  '${category.eta} min away',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : AppColors.secondaryText,
            ),
          ],
        ),
      ),
    );
  }
}

class DriverInfoCard extends StatelessWidget {
  const DriverInfoCard({
    super.key,
    required this.driver,
    this.onCallPressed,
  });

  final Driver driver;
  final VoidCallback? onCallPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryLight,
              child: Icon(Icons.person, size: 32, color: AppColors.primary),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    driver.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(driver.vehicle),
                  const SizedBox(height: 2),
                  Text(
                    '★ ${driver.rating.toStringAsFixed(1)} · ${driver.plate}',
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onCallPressed,
              tooltip: 'Call driver',
              icon: const Icon(Icons.call, color: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }
}

class StaleLocationWarning extends StatelessWidget {
  const StaleLocationWarning({super.key, required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.gps_off, color: AppColors.warning, size: 18),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Driver location updates delayed. Showing last known position.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          TextButton(
            onPressed: onRefresh,
            child: const Text('Sync'),
          ),
        ],
      ),
    );
  }
}

class EdgeCaseSimulatorButton extends StatelessWidget {
  const EdgeCaseSimulatorButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Reliability & Edge-Case Simulator',
      icon: const Icon(Icons.tune_rounded),
      onPressed: () {
        showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => const _EdgeCaseSimulatorSheet(),
        );
      },
    );
  }
}

class _EdgeCaseSimulatorSheet extends ConsumerWidget {
  const _EdgeCaseSimulatorSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookingControllerProvider);
    final connectivity = ref.read(connectivityServiceProvider);
    final realtime = ref.read(realtimeServiceProvider);
    final engine = ref.read(mockBackendEngineProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edge-Case & Real-Time Simulator',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'WS: ${state.wsConnectionState.name} · Status: ${state.status.label}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Simulate Offline Mode'),
                subtitle: Text(
                  connectivity.simulatedOverride == false
                      ? 'Forced offline (tap to restore live check)'
                      : (state.isOnline
                          ? 'Live internet check: Online'
                          : 'Live internet check: Offline'),
                ),
                value: connectivity.simulatedOverride == false,
                onChanged: (forceOffline) =>
                    connectivity.setOnline(forceOffline ? false : null),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.network_check, color: AppColors.primary),
                title: const Text('Check Real-Time Internet Now'),
                onTap: () async {
                  final online = await connectivity.checkNow();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          online
                              ? 'Internet connection is online.'
                              : 'No internet connection detected.',
                        ),
                      ),
                    );
                  }
                },
              ),
              if (state.rideId != null && state.status.isActiveRide) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pause Driver Location Updates'),
                  subtitle: const Text(
                    'Triggers stale location warning after 8s',
                  ),
                  value: realtime.isLocationUpdatesPaused,
                  onChanged: (pause) {
                    if (pause) {
                      realtime.pauseLocationUpdates();
                    } else {
                      realtime.resumeLocationUpdates();
                    }
                    Navigator.of(context).pop();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.cancel_schedule_send,
                    color: AppColors.danger,
                  ),
                  title: const Text('Simulate Driver Cancels Ride'),
                  onTap: () {
                    realtime.simulateDriverCancel(state.rideId!);
                    Navigator.of(context).pop();
                  },
                ),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                title: const Text('Inject Unexpected API Response (Next Call)'),
                onTap: () {
                  engine.forceUnexpectedResponse = true;
                  Navigator.of(context).pop();
                },
              ),
              if (state.rideId != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.sync, color: AppColors.primary),
                  title: const Text('Simulate App Resume (GET /api/rides/{id})'),
                  onTap: () {
                    ref.read(bookingControllerProvider.notifier).onAppResumed();
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class WsStatusPill extends StatelessWidget {
  const WsStatusPill({super.key, required this.state});
  final WsConnectionState state;

  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (state) {
      WsConnectionState.connected => (AppColors.success, 'Live'),
      WsConnectionState.connecting ||
      WsConnectionState.reconnecting =>
        (AppColors.warning, 'Syncing'),
      WsConnectionState.disconnected => (AppColors.secondaryText, 'Offline'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
