import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../application/evidence_providers.dart';
import '../domain/log_entry.dart';

/// Writes one line of the ride log. Time and place are taken at the tap that
/// opens the sheet.
Future<void> addLogEntry(
  BuildContext context,
  WidgetRef ref,
  String rideId,
) async {
  final moment = ref
      .read(evidenceControllerProvider)
      .capture(LogKind.checkpoint);
  if (moment == null) return;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _LogEntrySheet(rideId: rideId, moment: moment),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Saved in your log')));
  }
}

class _LogEntrySheet extends ConsumerStatefulWidget {
  const _LogEntrySheet({required this.rideId, required this.moment});
  final String rideId;
  final LogEntry moment;

  @override
  ConsumerState<_LogEntrySheet> createState() => _LogEntrySheetState();
}

class _LogEntrySheetState extends ConsumerState<_LogEntrySheet> {
  var _kind = LogKind.checkpoint;
  var _saving = false;
  final _place = TextEditingController();
  final _note = TextEditingController();
  final _name = TextEditingController();
  final _contact = TextEditingController();

  @override
  void dispose() {
    for (final c in [_place, _note, _name, _contact]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(evidenceControllerProvider)
          .save(
            widget.rideId,
            widget.moment,
            kind: _kind,
            place: _place.text,
            note: _note.text,
            witnessName: _name.text,
            witnessContact: _contact.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't save. Check that the phone has free storage.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final m = widget.moment;
    Widget field(TextEditingController c, String label, {Key? key}) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: TextField(
        key: key,
        controller: c,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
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
            Text('Add to log', style: t.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${Fmt.date(m.at)}, ${Fmt.time(m.at)}. ${Fmt.km(m.distanceM)} km. '
              '${m.hasPosition ? 'GPS position saved.' : 'No GPS right now: write down the place.'}',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in LogKind.values)
                  ChoiceChip(
                    label: Text(k.label),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
            ),
            field(_place, 'Place', key: const Key('log-place')),
            field(_note, 'Note'),
            if (_kind == LogKind.checkpoint || _kind == LogKind.witness) ...[
              field(_name, 'Witness name', key: const Key('log-witness')),
              field(_contact, 'Witness phone or email'),
            ],
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(label: 'Save', onPressed: _saving ? null : _save),
          ],
        ),
      ),
    );
  }
}
