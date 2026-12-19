import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/moderation_providers.dart';
import '../domain/moderation.dart';

/// Report a rider to REPSI. Answers true once the report is in.
Future<bool> showReportSheet(
  BuildContext context, {
  required String userId,
  required String groupId,
  required String name,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ReportSheet(userId, groupId, name),
    ) ??
    false;

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet(this.userId, this.groupId, this.name);
  final String userId;
  final String groupId;
  final String name;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _details = TextEditingController();
  ReportReason? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(moderationRepositoryProvider)!
          .report(
            userId: widget.userId,
            groupId: widget.groupId,
            reason: _reason!,
            details: _details.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "Couldn't send. Check your connection and try again.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Report ${widget.name}', style: t.headlineMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            "The report goes to REPSI. The rider isn't told about it. If you're in danger, call 112.",
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v),
            child: Column(
              children: [
                for (final r in ReportReason.values)
                  RadioListTile<ReportReason>(
                    value: r,
                    title: Text(r.label),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _details,
            maxLength: 1000,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What happened? (optional)',
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: t.bodySmall?.copyWith(color: AppColors.danger),
            ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Send report',
            loading: _busy,
            onPressed: _reason == null ? null : _send,
          ),
        ],
      ),
    );
  }
}
