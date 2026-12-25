import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../domain/journey.dart';

/// Picks the journey whose route the ride follows. Returns its id, `''` for
/// none, or null when closed.
Future<String?> showJourneyPicker(
  BuildContext context, {
  required List<Journey> journeys,
  String? selected,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * 0.8,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          0,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        children: [
          Text('Which route?', style: Theme.of(ctx).textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.md),
          for (final j in journeys)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.route_rounded),
              title: Text(j.name),
              subtitle: Text('${Fmt.km(j.distanceM, decimals: 0)} km'),
              trailing: j.id == selected
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(ctx).pop(j.id),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.block_rounded,
              color: AppColors.textMuted,
            ),
            title: const Text('No route'),
            trailing: selected == null ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.of(ctx).pop(''),
          ),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: 'Plan a new route',
            onPressed: () {
              Navigator.of(ctx).pop();
              ctx.push(Routes.journeyNew);
            },
          ),
        ],
      ),
    ),
  ),
);
