import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/models/route_line.dart';
import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/map_view.dart';
import '../../groups/application/groups_providers.dart';
import '../application/routes_providers.dart';
import '../data/routes_repository.dart';
import '../domain/journey.dart';

/// Plans a journey: start, destination, the way (the most ridden one
/// marked), the day to arrive, and optionally a group to ride it with.
class JourneyPlanScreen extends ConsumerStatefulWidget {
  const JourneyPlanScreen({super.key});

  @override
  ConsumerState<JourneyPlanScreen> createState() => _JourneyPlanScreenState();
}

class _JourneyPlanScreenState extends ConsumerState<JourneyPlanScreen> {
  final _fromText = TextEditingController();
  final _toText = TextEditingController();
  final _name = TextEditingController();
  GeoPlace? _from;
  GeoPlace? _to;
  List<GeoPlace> _choices = const [];
  bool _choosingFrom = true;
  List<PlannedRoute> _routes = const [];
  PlannedRoute? _route;
  PlannedRoute? _popular;
  late DateTime _startsOn = _today();
  DateTime? _finishBy;
  String? _groupId;
  bool _busy = false;
  String? _error;

  DateTime _today() {
    final n = ref.read(clockProvider)().toLocal();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _fromText.dispose();
    _toText.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } on RoutePlanException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(
        () => _error =
            'Couldn\'t reach the route planner. Check your connection.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _search(bool from) => _run(() async {
    final api = ref.read(routePlannerProvider);
    if (api == null) throw const RoutePlanException('offline');
    final q = (from ? _fromText : _toText).text;
    if (q.trim().length < 2) return;
    final found = await api.search(q);
    if (found.isEmpty) throw const RoutePlanException('not_found');
    setState(() {
      _choosingFrom = from;
      _choices = found;
    });
  });

  void _pick(GeoPlace p) {
    setState(() {
      if (_choosingFrom) {
        _from = p;
        _fromText.text = p.shortLabel;
      } else {
        _to = p;
        _toText.text = p.shortLabel;
      }
      _choices = const [];
      _routes = const [];
      _route = null;
    });
    if (_from != null && _to != null) _findRoutes();
  }

  Future<void> _findRoutes() => _run(() async {
    final api = ref.read(routePlannerProvider)!;
    var routes = await api.routes(_from!.point, _to!.point);
    if (routes.isEmpty) throw const RoutePlanException('not_found');
    // Which way do riders take? Only cells at least 3 riders used.
    try {
      final box = boxAround([for (final r in routes) ...r.points]);
      final pop = await ref.read(popularCellsProvider(box).future);
      routes = [
        for (final r in routes)
          r.withPopularity(popularityOf(r.points, pop.cells, pop.cellDeg)),
      ];
    } catch (_) {
      // Without the layer, the routes are still good.
    }
    final best = mostRidden(routes);
    setState(() {
      _routes = routes;
      _popular = routes.any((r) => r.popularity > 0) ? best : null;
      _route = best;
      _finishBy ??= _startsOn.add(
        Duration(days: (best!.distanceM / 100000).ceil().clamp(1, 60) - 1),
      );
    });
  });

  Future<void> _pickDate(bool start) async {
    final first = start ? _today() : _startsOn;
    final d = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: _today().add(const Duration(days: 730)),
      initialDate: start ? _startsOn : (_finishBy ?? first),
    );
    if (d == null) return;
    setState(() {
      if (start) {
        _startsOn = d;
        if (_finishBy != null && _finishBy!.isBefore(d)) _finishBy = d;
      } else {
        _finishBy = d;
      }
    });
  }

  Future<void> _save() => _run(() async {
    final c = ref.read(journeyControllerProvider);
    final r = _route!;
    final name = _name.text.trim().isEmpty
        ? '${_from!.shortLabel} to ${_to!.shortLabel}'
        : _name.text.trim();
    final id = c.newJourneyId();
    await c.save(
      Journey(
        id: id,
        name: name,
        from: _from!,
        to: _to!,
        route: r.points,
        distanceM: r.distanceM,
        startsOn: _startsOn,
        finishBy: _finishBy!,
        groupId: _groupId,
      ),
    );
    if (mounted) context.pushReplacement(Routes.journey(id));
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final groups = ref.watch(myGroupsProvider).value ?? const [];
    final r = _route;
    final perDay = r == null || _finishBy == null
        ? null
        : r.distanceM / (_finishBy!.difference(_startsOn).inDays + 1);
    return Scaffold(
      appBar: AppBar(title: const Text('Plan a journey')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          _placeField(_fromText, 'From', 'Coimbatore', true),
          _placeField(_toText, 'To', 'Chennai', false),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            InfoRow(
              icon: Icons.error_outline_rounded,
              color: AppColors.warning,
              text: _error!,
            ),
          for (final p in _choices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: Text(p.shortLabel),
              subtitle: Text(p.label, maxLines: 2),
              onTap: () => _pick(p),
            ),
          if (r != null) ...[
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 240,
              child: RepsiMap(
                key: ValueKey(r),
                center: _from!.point,
                route: RouteLine.through(r.points),
                otherLines: [
                  for (final o in _routes)
                    if (o != r) o.points,
                ],
                start: _from!.point,
                finish: _to!.point,
                fitRoute: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            RadioGroup<PlannedRoute>(
              groupValue: r,
              onChanged: (v) => setState(() => _route = v),
              child: Column(
                children: [
                  for (final o in _routes)
                    RadioListTile<PlannedRoute>(
                      contentPadding: EdgeInsets.zero,
                      value: o,
                      title: Text('${Fmt.km(o.distanceM, decimals: 0)} km'),
                      subtitle: Text(
                        [
                          if (o == _popular) 'Most ridden',
                          if (o.popularity > 0)
                            '${(o.popularity * 100).round()} % on popular roads',
                          if (o == _routes.first) 'Shortest',
                        ].join(' · ').ifEmpty('Another way'),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              'Routes © OpenStreetMap contributors, via FOSSGIS. Popular roads come from REPSI riders who share them.',
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'When'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start'),
              subtitle: Text(Fmt.date(_startsOn)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () => _pickDate(true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Arrive by'),
              subtitle: Text(
                _finishBy == null ? 'Pick a day' : Fmt.date(_finishBy!),
              ),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () => _pickDate(false),
            ),
            if (perDay != null)
              Text(
                'That is about ${Fmt.km(perDay, decimals: 0)} km a day.',
                style: t.bodyMedium,
              ),
            const SizedBox(height: AppSpacing.xl),
            TextField(
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name (optional)',
                hintText: '${_from!.shortLabel} to ${_to!.shortLabel}',
              ),
            ),
            if (groups.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              DropdownButtonFormField<String?>(
                initialValue: _groupId,
                decoration: const InputDecoration(
                  labelText: 'Ride it with a group',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Just me')),
                  for (final g in groups)
                    DropdownMenuItem(value: g.id, child: Text(g.name)),
                ],
                onChanged: (v) => setState(() => _groupId = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Members of the group see the journey and how far each of you has come, as kilometres only.',
                style: t.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: 'Start this journey',
              loading: _busy,
              onPressed: _finishBy == null ? null : _save,
            ),
          ],
        ],
      ),
    );
  }

  Widget _placeField(
    TextEditingController c,
    String label,
    String hint,
    bool from,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextField(
      controller: c,
      textInputAction: TextInputAction.search,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: IconButton(
          tooltip: 'Search',
          icon: const Icon(Icons.search_rounded),
          onPressed: _busy ? null : () => _search(from),
        ),
      ),
      // Search on submit only: the place service forbids search-as-you-type.
      onSubmitted: (_) => _search(from),
    ),
  );
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
