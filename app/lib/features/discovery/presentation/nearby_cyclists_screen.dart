import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../groups/application/groups_providers.dart';
import '../../groups/domain/group_models.dart';
import '../../profile/application/profile_providers.dart';

/// Coarse radar of nearby opted-in riders. No coordinates are ever shown
/// for non-members — only first name, distance bucket and direction.
class NearbyCyclistsScreen extends ConsumerWidget {
  const NearbyCyclistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final riders = ref.watch(previewNearbyRidersProvider);
    final discoverable =
        ref.watch(myProfileProvider).value?.discoveryEnabled ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Nearby riders')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          if (!discoverable)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: InfoRow(
                icon: Icons.visibility_off_outlined,
                text: 'You\'re hidden, so riders can\'t find you and you won\'t be matched.',
                actionLabel: 'Change',
                onAction: () => context.push(Routes.privacy),
              ),
            ),
          AspectRatio(aspectRatio: 1, child: _Radar(riders: riders)),
          const SizedBox(height: AppSpacing.xl),
          if (riders.isEmpty)
            const EmptyState(
              compact: true,
              title: 'No riders nearby',
              message:
                  'Riders who allow it appear here while you\'re both riding.',
            )
          else ...[
            const SectionHeader(title: 'Around you'),
            DividedColumn(
              children: [for (final r in riders) _RiderRow(rider: r)],
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'See group suggestion',
              onPressed: () => context.push(Routes.discovery),
            ),
            const SizedBox(height: AppSpacing.md),
            const PreviewBanner(
              message: 'Sample riders, shown in development builds only.',
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Other riders see only your first name and rough distance, never your exact location, until you\'re in the same group.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _RiderRow extends StatelessWidget {
  const _RiderRow({required this.rider});
  final NearbyRider rider;

  @override
  Widget build(BuildContext context) {
    final dir = switch (rider.direction) {
      RelativeDirection.ahead => 'ahead',
      RelativeDirection.behind => 'behind',
      RelativeDirection.alongside => 'alongside',
    };
    return ListTile(
      leading: RiderAvatar(name: rider.firstName),
      title: Text(rider.firstName),
      subtitle: Text(
        '${rider.distanceBucket} $dir, ${rider.sameHeading ? 'same direction' : 'different direction'}',
      ),
      trailing: Text(
        '${rider.speedKmh} km/h',
        style: AppTypography.metricM.copyWith(fontSize: 24),
      ),
    );
  }
}

class _Radar extends StatefulWidget {
  const _Radar({required this.riders});
  final List<NearbyRider> riders;

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${widget.riders.length} riders nearby',
    child: AnimatedBuilder(
      animation: _sweep,
      builder: (_, _) =>
          CustomPaint(painter: _RadarPainter(widget.riders, _sweep.value)),
    ),
  );
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.riders, this.t);
  final List<NearbyRider> riders;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.border;
    canvas.drawCircle(c, r, Paint()..color = AppColors.surface);
    for (final f in [1.0, 0.66, 0.33]) {
      canvas.drawCircle(c, r * f, ring);
    }
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);

    // Sweep.
    final sweepAngle = t * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      sweepAngle - 0.9,
      0.9,
      true,
      Paint()
        ..shader = SweepGradient(
          startAngle: sweepAngle - 0.9,
          endAngle: sweepAngle,
          colors: [
            AppColors.text.withValues(alpha: 0),
            AppColors.text.withValues(alpha: 0.14),
          ],
          transform: GradientRotation(0),
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Riders: placed by bucket + direction (coarse by design).
    for (var i = 0; i < riders.length; i++) {
      final rd = riders[i];
      final dist = switch (rd.distanceBucket) {
        '<100 m' => 0.3,
        '~200 m' => 0.6,
        _ => 0.88,
      };
      final base = switch (rd.direction) {
        RelativeDirection.ahead => -math.pi / 2,
        RelativeDirection.behind => math.pi / 2,
        RelativeDirection.alongside => 0.0,
      };
      final a = base + (i.isEven ? 0.35 : -0.35) * (i + 1) / riders.length;
      final p = c + Offset(math.cos(a), math.sin(a)) * r * dist;
      final color = rd.sameHeading ? AppColors.text : AppColors.textMuted;
      canvas.drawCircle(p, 6, Paint()..color = color);
      final tp = TextPainter(
        text: TextSpan(
          text: rd.firstName,
          style: const TextStyle(
            color: AppColors.text,
            fontFamily: AppTypography.family,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p + Offset(-tp.width / 2, 12));
    }

    // You.
    canvas.drawCircle(c, 8, Paint()..color = AppColors.flame);
    canvas.drawCircle(
      c,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.t != t || old.riders != riders;
}
