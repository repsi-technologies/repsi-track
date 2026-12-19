import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../tracking/application/tracking_providers.dart';
import '../application/evidence_providers.dart';
import '../domain/log_entry.dart';
import 'log_entry_sheet.dart';

/// The log of a ride and its files: GPX, KML and log book (ADR-022).
class EvidenceScreen extends ConsumerStatefulWidget {
  const EvidenceScreen({super.key, required this.rideId});
  final String rideId;

  @override
  ConsumerState<EvidenceScreen> createState() => _EvidenceScreenState();
}

class _EvidenceScreenState extends ConsumerState<EvidenceScreen> {
  EvidenceFormat? _exporting;

  Future<void> _export(EvidenceFormat f) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = f);
    try {
      await ref.read(evidenceControllerProvider).export(widget.rideId, f);
    } on StateError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't make the file. Check that the phone has free storage.",
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final live = ref.watch(
      rideRecorderProvider.select((r) => r.active && r.rideId == widget.rideId),
    );
    final log = ref.watch(rideLogProvider(widget.rideId)).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Log and export')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            const SectionHeader(title: 'Export'),
            Text(
              live
                  ? 'Everything up to now. Send yourself a copy every day, in case the phone gets lost.'
                  : 'Made on this phone from every recorded point.',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            DividedColumn(
              children: [
                for (final (f, what) in const [
                  (
                    EvidenceFormat.gpx,
                    'Track with the time of every point, and your checkpoints',
                  ),
                  (EvidenceFormat.kml, 'The same for Google Earth'),
                  (
                    EvidenceFormat.logBook,
                    'Spreadsheet: days, stops, gaps, checkpoints and witnesses',
                  ),
                ])
                  SettingsTile(
                    icon: Icons.ios_share_rounded,
                    title: f.label,
                    subtitle: _exporting == f ? 'Making the file…' : what,
                    onTap: _exporting == null ? () => _export(f) : null,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'The files show your exact start and finish, without the hidden zone.',
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.section),
            const SectionHeader(title: 'Log'),
            if (log.isEmpty)
              Text(
                live
                    ? 'Nothing yet. Add checkpoints, breaks, incidents and people who saw you.'
                    : 'No checkpoints were added on this ride.',
                style: t.bodyMedium,
              )
            else
              DividedColumn(
                children: [for (final e in log.reversed) _EntryRow(entry: e)],
              ),
            if (live) ...[
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'Add to log',
                onPressed: () => addLogEntry(context, ref, widget.rideId),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});
  final LogEntry entry;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      entry.place.isEmpty
          ? entry.kind.label
          : '${entry.kind.label}: ${entry.place}',
    ),
    subtitle: Text(
      [
        '${Fmt.date(entry.at)}, ${Fmt.time(entry.at)}, ${Fmt.km(entry.distanceM)} km',
        if (!entry.hasPosition) 'No GPS position',
        if (entry.note.isNotEmpty) entry.note,
        if (entry.witnessName.isNotEmpty) 'Witness: ${entry.witnessName}',
      ].join('\n'),
    ),
  );
}
