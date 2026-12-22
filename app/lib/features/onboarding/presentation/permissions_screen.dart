import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../rides/application/background_access.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/domain/location_access.dart';
import '../../tracking/presentation/browser_location_help.dart';

/// Explains each permission *before* the OS prompt (Play Store "prominent
/// disclosure"). Requests are real; results are shown per row.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

enum _Kind { location, notification, battery }

/// Phones only: notifications and battery exemptions go through
/// permission_handler, which has no web/desktop support.
bool get _isPhone =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class _Item {
  const _Item(
    this.kind,
    this.icon,
    this.title,
    this.why, {
    this.androidOnly = false,
    this.optional = false,
  });
  final _Kind kind;
  final IconData icon;
  final String title;
  final String why;
  final bool androidOnly;
  final bool optional;
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen>
    with WidgetsBindingObserver {
  static const _items = [
    _Item(
      _Kind.location,
      Icons.my_location_rounded,
      'Precise location',
      'REPSI TRACK collects your location to record your route, speed and distance during a ride you start, even when the app is closed or not in use. It stops when you finish the ride.',
    ),
    _Item(
      _Kind.notification,
      Icons.notifications_active_outlined,
      'Notifications',
      'Shows "Ride in progress" while you ride, so you can see that it is still recording.',
      optional: true,
    ),
    _Item(
      _Kind.battery,
      Icons.battery_charging_full_rounded,
      'Unrestricted battery',
      'Some phones (Xiaomi, Vivo, Oppo, Realme, Samsung) stop apps in the background. In the settings, tap Battery, then Unrestricted.',
      androidOnly: true,
      optional: true,
    ),
  ];

  final Map<_Kind, LocationAccess> _status = {};

  List<_Item> get _visible => [
    for (final i in _items)
      if (i.kind == _Kind.location ||
          (_isPhone &&
              (!i.androidOnly ||
                  defaultTargetPlatform == TargetPlatform.android)))
        i,
  ];

  static LocationAccess _fromStatus(PermissionStatus s) => s.isGranted
      ? LocationAccess.granted
      : s.isPermanentlyDenied
      ? LocationAccess.blocked
      : LocationAccess.denied;

  Future<LocationAccess> _check(_Kind k) async {
    if (k == _Kind.location) {
      return ref.read(locationAccessServiceProvider).check();
    }
    if (k == _Kind.battery) {
      return switch (await ref.read(backgroundAccessProvider).unrestricted()) {
        true => LocationAccess.granted,
        false => LocationAccess.denied,
        null => LocationAccess.unsupported,
      };
    }
    try {
      return _fromStatus(await Permission.notification.status);
    } catch (_) {
      return LocationAccess.unsupported;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // User may come back from system settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    for (final i in _visible) {
      final s = await _check(i.kind);
      if (mounted) setState(() => _status[i.kind] = s);
    }
  }

  Future<void> _request(_Item item) async {
    final loc = ref.read(locationAccessServiceProvider);
    if (_status[item.kind] == LocationAccess.blocked) {
      final opened = item.kind == _Kind.location
          ? await loc.openSettings()
          : await openAppSettings();
      if (!opened && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(browserLocationHelp())));
      }
      return;
    }
    if (item.kind == _Kind.battery) {
      await ref.read(backgroundAccessProvider).request();
      return; // Checked again when the rider comes back from the settings.
    }
    final s = item.kind == _Kind.location
        ? await loc.request()
        : _fromStatus(await Permission.notification.request());
    if (mounted) setState(() => _status[item.kind] = s);
  }

  bool get _locationGranted =>
      _status[_Kind.location] == LocationAccess.granted;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  Text('Before your first ride', style: t.displaySmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'REPSI TRACK only uses your location during a ride you start. Your exact position is shared only with your group and people you send a link to.',
                    style: t.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  DividedColumn(
                    children: [
                      for (final item in _visible)
                        _PermissionRow(
                          item: item,
                          status: _status[item.kind],
                          onAllow: () => _request(item),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: Column(
                children: [
                  PrimaryButton(
                    label: 'Start riding',
                    onPressed: () => context.go(Routes.home),
                  ),
                  if (!_locationGranted)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: Text(
                        'You can allow location later, when you start a ride.',
                        style: t.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.item,
    required this.status,
    required this.onAllow,
  });
  final _Item item;
  final LocationAccess? status;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final granted = status == LocationAccess.granted;
    final blocked = status == LocationAccess.blocked;
    final unsupported = status == LocationAccess.unsupported;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: ListTile(
        leading: Icon(item.icon),
        title: Text(item.optional ? '${item.title} (optional)' : item.title),
        subtitle: Text(
          unsupported
              ? 'Not available on this device.'
              : kIsWeb
              ? 'REPSI TRACK uses your location to record your route, speed and distance during a ride you start, while this page is on screen. It stops when you finish the ride.'
              : item.why,
        ),
        trailing: granted
            ? const Icon(Icons.check_rounded, semanticLabel: 'Allowed')
            : unsupported
            ? null
            : FilledButton(
                onPressed: onAllow,
                child: Text(
                  blocked ? (kIsWeb ? 'How to' : 'Settings') : 'Allow',
                ),
              ),
      ),
    );
  }
}
