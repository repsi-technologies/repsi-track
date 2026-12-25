import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../bikes/application/bikes_providers.dart';
import '../../bikes/presentation/bike_art.dart';
import '../../bikes/presentation/garage_screen.dart';
import '../../profile/application/profile_providers.dart';
import '../../routes/application/route_follow.dart';
import '../../routes/application/routes_providers.dart';
import '../../routes/domain/journey.dart';
import '../../routes/domain/route_follower.dart';
import '../../routes/presentation/journey_picker.dart';
import '../../routes/presentation/ride_weather_tile.dart';
import '../../sharing/application/share_controller.dart';
import '../../sharing/presentation/share_link.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../tracking/domain/location_access.dart';
import '../../tracking/presentation/browser_location_help.dart';
import '../application/background_access.dart';
import '../application/preflight.dart';

class StartRideScreen extends ConsumerWidget {
  const StartRideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final pre = ref.watch(preflightProvider);
    final opts = ref.watch(rideOptionsProvider);
    final preview = ref.watch(previewDataProvider);

    final onScreenOnly = ref.watch(recordsOnlyOnScreenProvider);
    final sharing = ref.watch(shareControllerProvider);
    final here = pre.value?.position;

    final bikes = ref.watch(bikesProvider).value ?? const [];
    final bike = switch (opts.bikeId) {
      '' => null,
      null => ref.watch(defaultBikeProvider),
      final id => ref.watch(bikeByIdProvider(id)),
    };

    final due = bike == null ? null : ref.watch(bikeDueProvider(bike.id));

    final journeys = [
      for (final j in ref.watch(journeysProvider).value ?? const <Journey>[])
        if (j.route.length > 1) j,
    ];
    final journey = journeys.where((j) => j.id == opts.journeyId).firstOrNull;

    final autoJoin =
        ref.watch(myProfileProvider).value?.autoJoinNearby ?? false;

    Future<void> start() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref
            .read(rideRecorderProvider.notifier)
            .start(
              discovery: autoJoin && opts.discovery,
              bikeId: preview && !bikes.any((b) => b.id == bike?.id)
                  ? null
                  : bike?.id,
              attempt: switch (opts.attempt?.trim()) {
                '' => 'Record attempt',
                final name => name,
              },
            );
        if (journey != null) {
          await ref
              .read(routeFollowProvider.notifier)
              .follow(FollowedRoute.fromJourney(journey));
        }
        // The next ride is an ordinary one again.
        ref
            .read(rideOptionsProvider.notifier)
            .set(opts.copyWith(attempt: () => null, journeyId: () => null));
        if (context.mounted) context.pushReplacement(Routes.liveRide);
      } on RideStartException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        ref.invalidate(preflightProvider);
      } on StateError {
        if (context.mounted) context.pushReplacement(Routes.liveRide);
      }
    }

    final ready = (pre.value?.canStart ?? false) || preview;

    // On a phone the checks fill the screen, so the button at the bottom
    // asks for location itself: a grey START RIDE with the way out out of
    // sight looked broken.
    final needsLocation =
        !preview &&
        switch (pre.value?.locationAccess) {
          LocationAccess.denied || LocationAccess.blocked => true,
          _ => false,
        };

    Future<void> allowLocation() async {
      final messenger = ScaffoldMessenger.of(context);
      final loc = ref.read(locationAccessServiceProvider);
      final access = await loc.request();
      if (access == LocationAccess.blocked && !(await loc.openSettings())) {
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text(
              onScreenOnly
                  ? browserLocationHelp()
                  : 'Allow location for REPSI TRACK in your system settings.',
            ),
          ),
        );
      }
      ref.invalidate(preflightProvider);
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => ref.invalidate(preflightProvider),
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.page,
                  ),
                  children: [
                    Text(
                      ready
                          ? 'READY TO RIDE'
                          : pre.isLoading
                          ? 'CHECKING GPS'
                          : 'NOT READY YET',
                      style: t.displayLarge,
                    ),
                    if (here != null) ...[
                      const SizedBox(height: AppSpacing.xl),
                      SizedBox(
                        height: 180,
                        child: RepsiMap(
                          // A new place needs a new camera.
                          key: ValueKey(here),
                          center: here,
                          zoom: 14.5,
                          me: here,
                          interactive: false,
                        ),
                      ),
                    ],
                    if (onScreenOnly) ...[
                      const SizedBox(height: AppSpacing.xl),
                      const InfoRow(
                        icon: Icons.stay_current_portrait_rounded,
                        color: AppColors.warning,
                        text: 'Keep this page open and the screen on while you ride. The browser stops GPS when the phone locks or you open another app.',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    pre.when(
                      loading: () => const InfoRow(
                        icon: Icons.satellite_alt_rounded,
                        text: 'Stand under open sky for the best signal.',
                      ),
                      error: (e, _) => const InfoRow(
                        icon: Icons.error_outline_rounded,
                        color: AppColors.danger,
                        text: "Couldn't run the checks on this device. Pull down to try again.",
                      ),
                      data: (r) => DividedColumn(
                        children: [
                          for (final check in r.checks) _CheckRow(check: check),
                        ],
                      ),
                    ),
                    if (pre.value?.backgroundRestricted ?? false) ...[
                      const SizedBox(height: AppSpacing.md),
                      SecondaryButton(
                        label: 'Allow background recording',
                        icon: Icons.battery_charging_full_rounded,
                        onPressed: () async {
                          await ref.read(backgroundAccessProvider).request();
                          ref.invalidate(preflightProvider);
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'This ride'),
                    ListTile(
                      key: const Key('ride-route'),
                      leading: const Icon(Icons.route_rounded),
                      title: Text(journey?.name ?? 'Follow a route'),
                      subtitle: Text(
                        journey == null
                            ? 'See your way on the map and the km to go'
                            : 'Shown on the map, no turn-by-turn directions',
                      ),
                      trailing: const Icon(Icons.expand_more_rounded),
                      onTap: () async {
                        if (journeys.isEmpty) {
                          await context.push(Routes.journeyNew);
                          return;
                        }
                        final id = await showJourneyPicker(
                          context,
                          journeys: journeys,
                          selected: journey?.id,
                        );
                        if (id == null) return;
                        final o = ref.read(rideOptionsProvider);
                        ref
                            .read(rideOptionsProvider.notifier)
                            .set(
                              o.copyWith(
                                journeyId: () => id.isEmpty ? null : id,
                              ),
                            );
                      },
                    ),
                    const Divider(),
                    if (here != null &&
                        ref.watch(routePlannerProvider) != null) ...[
                      RideWeatherTile(here: here, journeyId: journey?.id),
                      const Divider(),
                    ],
                    if (sharing.canShare) ...[
                      SettingsTile(
                        icon: Icons.share_location_rounded,
                        title: sharing.sharing ? 'Sharing live' : 'Share live',
                        subtitle: sharing.sharing
                            ? 'Your link goes live when you start'
                            : 'Send a link now; it goes live when you start',
                        onTap: () => shareLiveNow(context, ref),
                      ),
                      const Divider(),
                    ],
                    if (bikes.isNotEmpty) ...[
                      ListTile(
                        key: const Key('ride-bike'),
                        leading: bike == null
                            ? const Icon(Icons.pedal_bike_rounded)
                            : BikePicture(bike: bike, width: 56),
                        title: Text(bike?.name ?? 'No bike'),
                        subtitle: Text(
                          bike == null
                              ? 'Tap to pick one'
                              : due == null
                              ? 'Tap to change'
                              : 'Needs: $due',
                          style: due == null
                              ? null
                              : const TextStyle(color: AppColors.warning),
                        ),
                        trailing: const Icon(Icons.expand_more_rounded),
                        onTap: () async {
                          final id = await showBikePicker(
                            context,
                            bikes: bikes,
                            selected: bike?.id,
                          );
                          if (id == null) return;
                          final o = ref.read(rideOptionsProvider);
                          ref
                              .read(rideOptionsProvider.notifier)
                              .set(o.copyWith(bikeId: () => id));
                        },
                      ),
                      const Divider(),
                    ] else if (!preview) ...[
                      SettingsTile(
                        icon: Icons.pedal_bike_rounded,
                        title: 'Add your bike',
                        subtitle: 'Count the kilometres on each bike',
                        onTap: () => context.push(Routes.bikeNew),
                      ),
                      const Divider(),
                    ],
                    SwitchListTile(
                      value: opts.keepScreenOn,
                      onChanged: (v) => ref
                          .read(rideOptionsProvider.notifier)
                          .set(opts.copyWith(keepScreenOn: v)),
                      title: const Text('Keep screen on'),
                      subtitle: Text(
                        onScreenOnly
                            ? 'Leave this on: without it the phone locks and recording stops.'
                            : 'While the ride is recording and on screen. Uses more battery.',
                      ),
                    ),
                    const Divider(),
                    // Until Stage 8 all this does is allow auto-join, so it
                    // only shows to riders who turned that on.
                    if (autoJoin) ...[
                      SwitchListTile(
                        value: opts.discovery,
                        onChanged: (v) => ref
                            .read(rideOptionsProvider.notifier)
                            .set(opts.copyWith(discovery: v)),
                        title: const Text('Auto-join on this ride'),
                        subtitle: const Text(
                          'Join the group of riders on the same route. They see your place on the group map.',
                        ),
                      ),
                      const Divider(),
                    ],
                    SwitchListTile(
                      value: opts.attempt != null,
                      onChanged: (v) => ref
                          .read(rideOptionsProvider.notifier)
                          .set(
                            opts.copyWith(
                              attempt: () => v ? '' : null,
                              // Days of riding: save the battery.
                              // A browser would stop recording, though.
                              keepScreenOn: v && !onScreenOnly ? false : null,
                            ),
                          ),
                      title: const Text('Record attempt'),
                      subtitle: const Text(
                        'The clock never stops, there is no Pause, and you keep a log of checkpoints and witnesses.',
                      ),
                    ),
                    if (opts.attempt != null) ...[
                      TextFormField(
                        key: const Key('attempt-name'),
                        initialValue: opts.attempt,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Name of the attempt',
                          hintText: 'Kashmir to Kanyakumari',
                          counterText: '',
                        ),
                        onChanged: (v) => ref
                            .read(rideOptionsProvider.notifier)
                            .set(opts.copyWith(attempt: () => v)),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const InfoRow(
                        icon: Icons.info_outline_rounded,
                        text: 'Ask the record organisation first whether a phone counts as a GPS device. Ride with a second GPS tracker as well, and keep the phone on a power bank.',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.lg,
              ),
              child: needsLocation
                  ? PrimaryButton(
                      label: 'ALLOW LOCATION',
                      icon: Icons.my_location_rounded,
                      height: AppSpacing.rideControl,
                      onPressed: allowLocation,
                    )
                  : PrimaryButton(
                      label: 'START RIDE',
                      height: AppSpacing.rideControl,
                      onPressed: ready ? start : null,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check});
  final PreflightCheck check;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (check.state) {
      CheckState.ok => (Icons.check_rounded, AppColors.text),
      CheckState.warn => (Icons.error_outline_rounded, AppColors.warning),
      CheckState.fail => (Icons.close_rounded, AppColors.danger),
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(check.title),
      subtitle: Text(check.detail),
    );
  }
}
