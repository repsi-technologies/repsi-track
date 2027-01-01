import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/cards.dart';
import '../application/forecast_providers.dart';
import '../domain/forecast_text.dart';
import '../domain/ride_forecast.dart';

/// "Will I make it?": arrival, sunset and battery for the ride in progress.
Future<void> showForecast(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _ForecastSheet(),
);

class _ForecastSheet extends ConsumerWidget {
  const _ForecastSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final f = ref.watch(rideForecastProvider).forecast;
    final now = ref.watch(clockProvider)();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          0,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Will I make it?', style: t.headlineMedium),
            const SizedBox(height: AppSpacing.lg),
            DividedColumn(
              children: [
                _Line(
                  icon: Icons.flag_rounded,
                  title: f?.destination == null
                      ? 'Arrival'
                      : 'Arrival in ${f!.destination}',
                  value: _arrival(f),
                ),
                _Line(
                  icon: Icons.wb_twilight_rounded,
                  title: 'Sunset',
                  value: _sunset(f),
                  warn: f?.dark(now) ?? false,
                ),
                _Line(
                  icon: Icons.battery_5_bar_rounded,
                  title: 'Phone battery',
                  value: _battery(f),
                  warn: f?.batteryShort(now) ?? false,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'An estimate from this ride so far, breaks included. Hills, wind and a longer stop change it.',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  static String _arrival(RideForecast? f) => f?.remainingM == null
      ? 'Follow a journey to see when you arrive.'
      : f!.arrivesAt == null
      ? 'Needs 10 minutes and 2 km of riding.'
      : 'About ${Fmt.time(f.arrivesAt!)}, ${Fmt.km(f.remainingM!)} km to go';

  static String _sunset(RideForecast? f) => f?.sunsetAt == null
      ? 'Waiting for GPS.'
      : f!.sunsetAtM == null
      ? Fmt.time(f.sunsetAt!)
      : '${Fmt.time(f.sunsetAt!)}, around ${ForecastText.km(f.sunsetAtM!)}';

  static String _battery(RideForecast? f) {
    if (f?.batteryPercent == null) return 'This device doesn\'t say.';
    if (f!.charging) return '${f.batteryPercent}%, charging';
    if (f.batteryEndsAt == null) {
      return '${f.batteryPercent}%. How long it lasts shows after a while of riding.';
    }
    final at = f.batteryEndsAtM == null
        ? ''
        : ', around ${ForecastText.km(f.batteryEndsAtM!)}';
    return '${f.batteryPercent}%, runs out at about ${Fmt.time(f.batteryEndsAt!)}$at';
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.title,
    required this.value,
    this.warn = false,
  });
  final IconData icon;
  final String title;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: warn ? AppColors.warning : AppColors.text),
    title: Text(title),
    subtitle: Text(
      value,
      style: TextStyle(color: warn ? AppColors.warning : null),
    ),
  );
}
