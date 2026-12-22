import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/rides_providers.dart';
import '../domain/ride_models.dart';

/// Asks the rider for a ride's name. The field starts empty (or with the
/// current name when renaming); the app never suggests one.
///
/// Returns what was typed when saved (blank = no name), or null when the
/// rider skipped or closed the sheet. The ride is saved either way.
Future<String?> showRideNameSheet(
  BuildContext context, {
  String? current,
  bool justFinished = false,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) =>
      _RideNameSheet(current: current, justFinished: justFinished),
);

class _RideNameSheet extends StatefulWidget {
  const _RideNameSheet({this.current, required this.justFinished});
  final String? current;
  final bool justFinished;

  @override
  State<_RideNameSheet> createState() => _RideNameSheetState();
}

class _RideNameSheetState extends State<_RideNameSheet> {
  late final _name = TextEditingController(text: widget.current ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_name.text);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        AppSpacing.xxl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.justFinished ? 'Ride saved. Name it?' : 'Name this ride',
            style: t.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            widget.justFinished
                ? 'Give it a name you\'ll recognise. You can also do it later from the ride.'
                : 'Leave it empty to remove the name.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          TextField(
            key: const Key('ride-name-field'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              LengthLimitingTextInputFormatter(RideRecord.maxNameLength),
            ],
            decoration: const InputDecoration(
              labelText: 'Ride name',
              hintText: 'e.g. Coimbatore to Ooty, Sunday hills',
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpacing.xxl),
          PrimaryButton(label: 'Save name', onPressed: _save),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            label: widget.justFinished ? 'Skip' : 'Cancel',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// Rename flow for a finished ride, from the summary or the history.
Future<void> renameRide(
  BuildContext context,
  WidgetRef ref,
  RideRecord ride,
) async {
  final name = await showRideNameSheet(context, current: ride.name);
  if (name == null || !context.mounted) return;
  try {
    await ref.read(rideEditorProvider).rename(ride.id, name);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Couldn\'t rename: this ride is only on the server. Try again when you\'re online.',
        ),
      ),
    );
  }
}
