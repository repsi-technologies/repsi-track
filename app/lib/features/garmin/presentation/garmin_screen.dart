import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/open_link.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../rides/presentation/ride_name_sheet.dart';
import '../../rides/application/rides_providers.dart';
import '../application/fit_import.dart';
import '../application/garmin_providers.dart';
import '../data/garmin_api.dart';

/// Garmin in REPSI (ADR-028): import a FIT file today; the Garmin Connect
/// link once Garmin has approved REPSI. Says plainly what is live and what
/// isn't.
class GarminScreen extends ConsumerStatefulWidget {
  const GarminScreen({super.key});

  @override
  ConsumerState<GarminScreen> createState() => _GarminScreenState();
}

class _GarminScreenState extends ConsumerState<GarminScreen> {
  bool _busy = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _importFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'FIT activity',
          extensions: ['fit', 'FIT'],
          // Android and iOS don't know a FIT type: any file, checked after.
          mimeTypes: ['application/vnd.ant.fit', 'application/octet-stream'],
          uniformTypeIdentifiers: ['public.data'],
          webWildCards: ['.fit'],
        ),
      ],
    );
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(fitImporterProvider)
          .import(await file.readAsBytes());
      if (!mounted) return;
      final name = await showRideNameSheet(context, justFinished: true);
      if (name != null) await ref.read(rideEditorProvider).rename(id, name);
      if (mounted) context.push(Routes.rideSummary(id));
    } on FitImportException catch (e) {
      _say(e.message);
    } catch (_) {
      _say('Couldn\'t read that file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    try {
      final url = await ref.read(garminControllerProvider).authorizeUrl();
      if (mounted) await openLink(context, url.toString());
    } catch (_) {
      _say('Couldn\'t reach Garmin. Try again in a moment.');
    }
  }

  Future<void> _importInbox() async {
    setState(() => _busy = true);
    try {
      final n = await ref.read(garminControllerProvider).importInbox();
      _say(n == 0 ? 'Nothing new to import.' : '$n rides imported.');
    } catch (_) {
      _say('Couldn\'t import. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final status =
        ref.watch(garminStatusProvider).value ?? GarminStatus.unavailable;
    final inbox = ref.watch(garminInboxProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Garmin')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Text('GARMIN', style: t.displaySmall),
          const SizedBox(height: AppSpacing.sm),
          Text('Bring rides from your Garmin into REPSI.', style: t.bodyMedium),
          const SizedBox(height: AppSpacing.xxl),
          const SectionHeader(title: 'Import a ride file'),
          Text(
            'In Garmin Connect, open an activity, tap ⋯ and Export File (Export Original on the website). Pick the .fit file here. It becomes a ride like any other, with your hidden start and finish.',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Import FIT file',
            icon: Icons.upload_file_rounded,
            loading: _busy,
            onPressed: _importFile,
          ),
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Garmin Connect'),
          if (!status.available) ...[
            Text(
              'Rides sent to REPSI automatically after each ride, like Strava does. This needs Garmin to approve REPSI for its Connect Developer Program first.',
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            const SecondaryButton(label: 'Coming soon', onPressed: null),
          ] else if (!status.connected) ...[
            Text(
              'After each ride your watch syncs, Garmin sends the finished activity to REPSI. You can disconnect at any time.',
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(label: 'Connect Garmin', onPressed: _connect),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => ref.invalidate(garminStatusProvider),
              child: const Text('I\'ve connected: check again'),
            ),
          ] else ...[
            InfoRow(
              icon: Icons.link_rounded,
              text: status.connectedAt == null
                  ? 'Connected to Garmin Connect.'
                  : 'Connected since ${Fmt.date(status.connectedAt!)}.',
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: inbox.isEmpty
                  ? 'No new rides from Garmin'
                  : 'Import ${inbox.length} new rides',
              loading: _busy,
              onPressed: inbox.isEmpty ? null : _importInbox,
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Disconnect Garmin',
              onPressed: () => ref.read(garminControllerProvider).disconnect(),
            ),
          ],
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Live from the watch?'),
          Text(
            'Not yet. Garmin sends activities when they are finished, never during the ride. Live position from a Garmin needs a REPSI app for the watch (Connect IQ) that sends it through your phone. Until then, record with REPSI on the phone for live links and the group map.',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Heart rate from your Garmin is already shown on the ride summary when Garmin Connect shares it with Health Connect or Apple Health.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
