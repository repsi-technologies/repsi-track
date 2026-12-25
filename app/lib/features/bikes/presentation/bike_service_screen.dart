import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../application/bikes_providers.dart';
import '../domain/bike_service.dart';

/// What a bike needs and after how many kilometres (ADR-033).
class BikeServiceScreen extends ConsumerWidget {
  const BikeServiceScreen({super.key, required this.bikeId});
  final String bikeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bike = ref.watch(bikeByIdProvider(bikeId));
    if (bike == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          title: 'Bike not found',
          message: 'It may have been removed on another phone.',
        ),
      );
    }

    Future<void> save(ServiceKind k, ServiceRule r) => ref
        .read(bikeControllerProvider)
        .saveService(bikeId, bike.service.change(k, r));

    Future<void> done(ServiceStatus s) async {
      final messenger = ScaffoldMessenger.of(context);
      await save(s.kind, s.rule.copyWith(doneAt: ref.read(clockProvider)()));
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('${s.kind.label}: done. Counting from 0 km.'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => save(s.kind, s.rule),
            ),
          ),
        );
    }

    Future<void> change(ServiceStatus s) async {
      final r = await showModalBottomSheet<ServiceRule>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _RuleSheet(status: s),
      );
      if (r != null) await save(s.kind, r);
    }

    return Scaffold(
      appBar: AppBar(title: Text('Service: ${bike.name}')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          DividedColumn(
            children: [
              for (final s in ref.watch(bikeServiceProvider(bikeId)))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => change(s),
                  title: Text(s.kind.label),
                  subtitle: Text(
                    !s.rule.on
                        ? 'Off'
                        : s.due
                        ? 'Due now: ${Fmt.km(s.sinceM, decimals: 0)} of ${s.rule.everyKm} km'
                        : '${Fmt.km(s.sinceM, decimals: 0)} of ${s.rule.everyKm} km',
                    style: s.due
                        ? const TextStyle(color: AppColors.warning)
                        : null,
                  ),
                  trailing: s.rule.on
                      ? TextButton(
                          onPressed: () => done(s),
                          child: const Text('Done'),
                        )
                      : null,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const InfoRow(
            icon: Icons.info_outline_rounded,
            text: 'Counted from the rides you recorded or imported on this bike. The distances are common advice: tap one to change it. Rain and dust wear a bike faster.',
          ),
        ],
      ),
    );
  }
}

class _RuleSheet extends StatefulWidget {
  const _RuleSheet({required this.status});
  final ServiceStatus status;

  @override
  State<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<_RuleSheet> {
  late final _km = TextEditingController(text: '${widget.status.rule.everyKm}');
  late bool _on = widget.status.rule.on;
  String? _error;

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  void _save() {
    final km = int.tryParse(_km.text);
    if (km == null || km < 1 || km > ServicePlan.maxKm) {
      setState(() => _error = 'Enter 1 to ${ServicePlan.maxKm}');
      return;
    }
    Navigator.pop(context, widget.status.rule.copyWith(everyKm: km, on: _on));
  }

  @override
  Widget build(BuildContext context) => Padding(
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
        Text(
          widget.status.kind.label,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _on,
          onChanged: (v) => setState(() => _on = v),
          title: const Text('Remind me'),
        ),
        TextField(
          controller: _km,
          enabled: _on,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Every how many km',
            errorText: _error,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(label: 'Save', onPressed: _save),
      ],
    ),
  );
}
