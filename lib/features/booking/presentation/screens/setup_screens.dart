import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/config/app_environment.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../providers/booking_providers.dart';
import '../widgets/ride_widgets.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() async {
      await ref.read(bookingControllerProvider.notifier).loadNearbyDrivers();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (mounted) context.go(AppRoutes.home);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(27),
              ),
              child: const Icon(
                Icons.local_taxi,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppEnvironment.appName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text('Your ride, your way'),
            const SizedBox(height: 30),
            const CircularProgressIndicator(strokeWidth: 2),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final mapHeight =
                (constraints.maxHeight * 0.42).clamp(200.0, 340.0);
            return SingleChildScrollView(
              child: ResponsiveContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.local_taxi,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            AppEnvironment.appName,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 21,
                            ),
                          ),
                        ),
                        const EdgeCaseSimulatorButton(),
                        const CircleAvatar(
                          backgroundColor: AppColors.primaryLight,
                          child: Icon(Icons.person, color: AppColors.primary),
                        ),
                      ],
                    ),
                    if (!s.isOnline) ...[
                      const SizedBox(height: 12),
                      OfflineBanner(onRetry: controller.loadNearbyDrivers),
                    ],
                    const SizedBox(height: 18),
                    const SectionTitle(
                      'Where would you like to go?',
                      subtitle: 'Book a ride in just a few steps',
                    ),
                    const SizedBox(height: 16),
                    MapPlaceholder(
                      height: mapHeight,
                      nearbyDrivers: s.nearbyDrivers,
                      isOffline: !s.isOnline,
                      badgeText: s.isLoadingNearby
                          ? 'Finding nearby drivers...'
                          : '${s.nearbyDrivers.length} drivers nearby',
                    ),
                    if (s.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      AppErrorView(
                        message: s.errorMessage!,
                        onRetry: controller.loadNearbyDrivers,
                      ),
                    ],
                    const SizedBox(height: 18),
                    LocationSummary(
                      pickup: s.pickup,
                      destination: s.destination,
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Book a ride',
                      icon: Icons.arrow_forward,
                      onPressed: () => context.push(AppRoutes.locations),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class LocationSelectionScreen extends ConsumerStatefulWidget {
  const LocationSelectionScreen({super.key});

  @override
  ConsumerState<LocationSelectionScreen> createState() =>
      _LocationSelectionScreenState();
}

class _LocationSelectionScreenState
    extends ConsumerState<LocationSelectionScreen> {
  late final TextEditingController _pickup;
  late final TextEditingController _destination;

  static const _suggestedPlaces = [
    ('City Center', 'Main commercial district'),
    ('Airport Terminal', 'International airport'),
    ('Shopping Mall', 'Central shopping mall'),
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(bookingControllerProvider);
    _pickup = TextEditingController(text: state.pickup);
    _destination = TextEditingController(text: state.destination);
  }

  @override
  void dispose() {
    _pickup.dispose();
    _destination.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.read(bookingControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose locations'),
        actions: const [EdgeCaseSimulatorButton()],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MapPlaceholder(height: 190),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          TextField(
                            controller: _pickup,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(
                                Icons.my_location,
                                color: AppColors.success,
                              ),
                              labelText: 'Pickup location',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _destination,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(
                                Icons.location_on,
                                color: AppColors.primary,
                              ),
                              labelText: 'Destination',
                              hintText: 'Enter destination',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Swap pickup and destination',
                      onPressed: () {
                        if (_destination.text.trim().isEmpty) return;
                        final tmp = _pickup.text;
                        _pickup.text = _destination.text;
                        _destination.text = tmp;
                      },
                      icon: const Icon(Icons.swap_vert_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'SUGGESTED PLACES',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.secondaryText,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                for (final place in _suggestedPlaces)
                  _PlaceTile(
                    title: place.$1,
                    subtitle: place.$2,
                    onTap: () => _destination.text = place.$1,
                  ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: 'Continue',
                  onPressed: () {
                    if (_pickup.text.trim().isEmpty ||
                        _destination.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please enter both pickup and destination.',
                          ),
                        ),
                      );
                      return;
                    }
                    c.setPickup(_pickup.text.trim());
                    c.setDestination(_destination.text.trim());
                    context.push(AppRoutes.categories);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const CircleAvatar(
        backgroundColor: AppColors.primaryLight,
        child: Icon(Icons.place_outlined, color: AppColors.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      onTap: onTap,
    );
  }
}

class RideCategoryScreen extends ConsumerWidget {
  const RideCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final c = ref.read(bookingControllerProvider.notifier);
    final categories = s.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose your ride'),
        actions: const [EdgeCaseSimulatorButton()],
      ),
      body: SafeArea(
        child: categories.isEmpty
            ? const AppEmptyView(
                title: 'No rides available',
                subtitle: 'No ride categories are currently available.',
              )
            : SingleChildScrollView(
                child: ResponsiveContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle(
                        'Select a ride',
                        subtitle: 'Choose the ride that suits you',
                      ),
                      const SizedBox(height: 16),
                      const MapPlaceholder(height: 180, showRoute: true),
                      const SizedBox(height: 16),
                      LocationSummary(
                        pickup: s.pickup,
                        destination: s.destination,
                      ),
                      const SizedBox(height: 16),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: categories.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = categories[index];
                          final selectedId =
                              s.selectedCategory?.id ?? categories.first.id;
                          return RideCategoryCard(
                            category: item,
                            selected: selectedId == item.id,
                            onTap: () => c.selectCategory(item),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      PrimaryButton(
                        label:
                            'Continue · \$${(s.selectedCategory ?? categories.first).price.toStringAsFixed(2)}',
                        onPressed: () => context.push(AppRoutes.fare),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class FareScreen extends ConsumerStatefulWidget {
  const FareScreen({super.key});

  @override
  ConsumerState<FareScreen> createState() => _FareScreenState();
}

class _FareScreenState extends ConsumerState<FareScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(bookingControllerProvider.notifier).estimateFare(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);
    final category = s.selectedCategory ?? s.categories.first;
    final estimate = s.fareEstimate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fare estimate'),
        actions: const [EdgeCaseSimulatorButton()],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!s.isOnline) ...[
                  OfflineBanner(onRetry: controller.estimateFare),
                  const SizedBox(height: 12),
                ],
                const MapPlaceholder(height: 200, showRoute: true),
                const SizedBox(height: 18),
                LocationSummary(
                  pickup: s.pickup,
                  destination: s.destination,
                ),
                const SizedBox(height: 20),
                const SectionTitle('Your trip estimate'),
                const SizedBox(height: 14),
                if (s.isEstimating)
                  const AppLoadingView(message: 'Calculating fare & ETA...')
                else if (s.errorMessage != null)
                  AppErrorView(
                    message: s.errorMessage!,
                    onRetry: controller.estimateFare,
                  )
                else ...[
                  InfoTile(
                    icon: Icons.route,
                    title: 'Distance',
                    value: '${s.distanceKm.toStringAsFixed(1)} km',
                  ),
                  const SizedBox(height: 14),
                  InfoTile(
                    icon: Icons.schedule,
                    title: 'Travel time',
                    value: '${s.durationMin} minutes (pickup in ${s.eta} min)',
                  ),
                  const SizedBox(height: 14),
                  InfoTile(
                    icon: Icons.directions_car,
                    title: 'Ride type',
                    value: category.name,
                  ),
                  if (estimate != null) ...[
                    const SizedBox(height: 14),
                    InfoTile(
                      icon: Icons.receipt_long,
                      title: 'Fare breakdown',
                      value:
                          'Base \$${estimate.baseFare.toStringAsFixed(2)} + Distance \$${estimate.distanceFare.toStringAsFixed(2)}',
                    ),
                  ],
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Estimated fare',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '\$${s.fare.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Review booking',
                    onPressed: () => context.push(AppRoutes.confirmation),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BookingConfirmationScreen extends ConsumerWidget {
  const BookingConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(bookingControllerProvider);
    final controller = ref.read(bookingControllerProvider.notifier);
    final category = s.selectedCategory ?? s.categories.first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirm your ride'),
        actions: const [EdgeCaseSimulatorButton()],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!s.isOnline) ...[
                  OfflineBanner(
                    onRetry: () async {
                      final ok = await controller.confirmBooking();
                      if (ok && context.mounted) {
                        context.go(AppRoutes.searching);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                const SectionTitle(
                  'Almost there!',
                  subtitle: 'Check your trip details before booking',
                ),
                const SizedBox(height: 18),
                const MapPlaceholder(height: 190, showRoute: true),
                const SizedBox(height: 16),
                LocationSummary(
                  pickup: s.pickup,
                  destination: s.destination,
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        InfoTile(
                          icon: Icons.directions_car,
                          title: 'Ride category',
                          value: category.name,
                        ),
                        const Divider(height: 24),
                        const InfoTile(
                          icon: Icons.payments_outlined,
                          title: 'Payment method',
                          value: 'Cash',
                        ),
                        const Divider(height: 24),
                        InfoTile(
                          icon: Icons.receipt_long,
                          title: 'Total estimated fare',
                          value: '\$${s.fare.toStringAsFixed(2)}',
                        ),
                      ],
                    ),
                  ),
                ),
                if (s.errorMessage != null) ...[
                  const SizedBox(height: 14),
                  AppErrorView(
                    message: s.errorMessage!,
                    onRetry: () async {
                      final ok = await controller.confirmBooking();
                      if (ok && context.mounted) {
                        context.go(AppRoutes.searching);
                      }
                    },
                  ),
                ],
                const SizedBox(height: 20),
                PrimaryButton(
                  label: s.isBookingInFlight
                      ? 'Requesting ride...'
                      : 'Confirm booking',
                  loading: s.isBookingInFlight,
                  onPressed: s.isBookingInFlight
                      ? null
                      : () async {
                          final ok = await controller.confirmBooking();
                          if (ok && context.mounted) {
                            context.go(AppRoutes.searching);
                          }
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
