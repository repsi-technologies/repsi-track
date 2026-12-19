import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status.dart';
import '../../rides/application/gps_readiness.dart';

/// Under START RIDE: whether the GPS is ready, before the rider commits.
class GpsLine extends ConsumerStatefulWidget {
  const GpsLine({super.key});

  @override
  ConsumerState<GpsLine> createState() => _GpsLineState();
}

class _GpsLineState extends ConsumerState<GpsLine> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(gpsReadinessProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gps = ref.watch(gpsReadinessProvider);
    final r = gps.value;
    if (!gps.isLoading && r == null) return const SizedBox.shrink();
    final text = switch (r?.state) {
      null => 'Finding GPS',
      GpsState.ready => 'GPS ready, within ${r!.accuracyM!.round()} m',
      GpsState.weak => 'GPS is weak here. Open sky helps',
      GpsState.off => 'Location is turned off on this phone',
      GpsState.notAllowed => 'START RIDE asks for your location first',
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        children: [
          SignalBars(
            quality: r?.state == GpsState.weak
                ? GpsQuality.weak
                : GpsQuality.fromAccuracy(r?.accuracyM),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}
