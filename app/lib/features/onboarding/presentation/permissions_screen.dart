import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/status.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/domain/location_access.dart';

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
      'Records your route, speed and distance while a ride is active. With the screen locked, Android shows a "Ride in progress" notification and iOS shows the blue location pill.',
    ),
    _Item(
      _Kind.notification,
      Icons.notifications_active_outlined,
      'Notifications',
      'Ride status, group invitations, riders joining or leaving, and SOS alerts.',
      optional: true,
    ),
    _Item(
      _Kind.battery,
      Icons.battery_charging_full_rounded,
      'Unrestricted battery',
      'Some phones (Xiaomi, Vivo, Oppo, Realme, Samsung) stop apps in the background. This keeps your ride recording.',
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

  static Permission _perm(_Kind k) => switch (k) {
    _Kind.notification => Permission.notification,
    _ => Permission.ignoreBatteryOptimizations,
  };

  static LocationAccess _fromStatus(PermissionStatus s) => s.isGranted
      ? LocationAccess.granted
      : s.isPermanentlyDenied
      ? LocationAccess.blocked
      : LocationAccess.denied;

  Future<LocationAccess> _check(_Kind k) async {
    if (k == _Kind.location) {
      return ref.read(locationAccessServiceProvider).check();
    }
    try {
      return _fromStatus(await _perm(k).status);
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location is blocked for this site. Click the icon left of the address bar → Site settings → Location → Allow.',
            ),
          ),
        );
      }
      return;
    }
    final s = item.kind == _Kind.location
        ? await loc.request()
        : _fromStatus(await _perm(item.kind).request());
    if (mounted) setState(() => _status[item.kind] = s);
  }

  bool get _locationGranted =>
      _status[_Kind.location] == LocationAccess.granted;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                children: [
                  Text('Before your first ride', style: t.headlineMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'REPSI TRACK only uses your location during a ride you start. Your exact position is shared only with your group and people you send a link to.',
                    style: t.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  for (final item in _visible) ...[
                    _PermissionCard(
                      item: item,
                      status: _status[item.kind],
                      onAllow: () => _request(item),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                children: [
                  PrimaryButton(
                    label: 'Start riding',
                    icon: Icons.pedal_bike_rounded,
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

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.item,
    required this.status,
    required this.onAllow,
  });
  final _Item item;
  final LocationAccess? status;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final granted = status == LocationAccess.granted;
    final blocked = status == LocationAccess.blocked;
    final unsupported = status == LocationAccess.unsupported;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: granted
              ? AppColors.flame.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.icon, color: AppColors.flameBright),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(item.title, style: t.titleMedium)),
              if (granted)
                const StatusPill(
                  label: 'Allowed',
                  color: AppColors.success,
                  icon: Icons.check_rounded,
                  dense: true,
                )
              else if (item.optional)
                Text('Optional', style: t.labelSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            unsupported
                ? 'Not available on this device — ride tracking needs the phone app.'
                : item.why,
            style: t.bodySmall,
          ),
          if (!granted && !unsupported) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: AppColors.flameSoft,
                  foregroundColor: AppColors.flameBright,
                ),
                onPressed: onAllow,
                child: Text(
                  blocked
                      ? (kIsWeb ? 'How to allow' : 'Open settings')
                      : 'Allow',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
