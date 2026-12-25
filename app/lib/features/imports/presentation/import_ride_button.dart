import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/widgets/buttons.dart';
import '../../rides/application/rides_providers.dart';
import '../../rides/presentation/ride_name_sheet.dart';
import '../application/ride_import.dart';

/// Picks an activity file, imports it, asks for a name and opens the ride.
class ImportRideButton extends ConsumerStatefulWidget {
  const ImportRideButton({super.key, required this.label});
  final String label;

  @override
  ConsumerState<ImportRideButton> createState() => _ImportRideButtonState();
}

class _ImportRideButtonState extends ConsumerState<ImportRideButton> {
  bool _busy = false;

  /// Phones don't know a FIT type and name GPX differently: any file there,
  /// checked after it is picked.
  static XTypeGroup get _files =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? const XTypeGroup(label: 'Ride file', mimeTypes: ['*/*'])
      : const XTypeGroup(
          label: 'Ride file',
          extensions: ['fit', 'gpx', 'zip'],
          uniformTypeIdentifiers: ['public.data'],
        );

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final file = await openFile(acceptedTypeGroups: [_files]);
      if (file == null) return;
      if (await file.length() > RideImporter.maxBytes) {
        return _say('That file is too big to be a ride.');
      }
      final id = await ref
          .read(rideImporterProvider)
          .import(await file.readAsBytes());
      if (!mounted) return;
      final name = await showRideNameSheet(context, justFinished: true);
      if (name != null) await ref.read(rideEditorProvider).rename(id, name);
      if (mounted) context.push(Routes.rideSummary(id));
    } on RideImportException catch (e) {
      _say(e.message);
    } catch (_) {
      _say('Couldn\'t read that file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PrimaryButton(
    label: widget.label,
    icon: Icons.upload_file_rounded,
    loading: _busy,
    onPressed: _import,
  );
}
