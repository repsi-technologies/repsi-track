import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/geo_point.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../application/ride_weather.dart';
import '../domain/ride_weather.dart';

/// "Wind and weather" before a ride. Asks the server only when tapped.
class RideWeatherTile extends ConsumerStatefulWidget {
  const RideWeatherTile({super.key, required this.here, this.journeyId});
  final GeoPoint here;
  final String? journeyId;

  @override
  ConsumerState<RideWeatherTile> createState() => _RideWeatherTileState();
}

class _RideWeatherTileState extends ConsumerState<RideWeatherTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return SettingsTile(
        icon: Icons.air_rounded,
        title: 'Wind and weather',
        subtitle: widget.journeyId == null
            ? 'The next hours around here'
            : 'The next hours along your route',
        onTap: () => setState(() => _open = true),
      );
    }
    final plan = (here: widget.here, journeyId: widget.journeyId);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Wind and weather', style: t.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          ref
              .watch(rideWeatherProvider(plan))
              .when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => InfoRow(
                  icon: Icons.cloud_off_rounded,
                  text: 'No forecast right now. You can ride without it.',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(rideWeatherProvider(plan)),
                ),
                data: (list) => list.isEmpty
                    ? const InfoRow(
                        icon: Icons.cloud_off_rounded,
                        text: 'No forecast for here.',
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final w in list) _HourRow(weather: w),
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () => launchUrl(
                                Uri.parse('https://www.met.no/en'),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: Text(
                                'Data from MET Norway',
                                style: t.bodySmall,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
        ],
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.weather});
  final StopWeather weather;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (:stop, :hour) = weather;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Fmt.time(stop.at), style: t.titleSmall),
                if (stop.km != null)
                  Text(
                    stop.km == 0 ? 'Start' : 'km ${stop.km}',
                    style: t.bodySmall,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(windWords(hour, stop.headingDeg), style: t.titleSmall),
                Text(
                  '${hour.tempC.round()}°C, ${rainWords(hour).toLowerCase()}',
                  style: t.bodySmall?.copyWith(
                    color: hour.wet ? AppColors.warning : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
