import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/router.dart';
import 'core/theme/app_theme.dart';
import 'features/groups/application/auto_join_controller.dart';
import 'features/groups/application/invite_links.dart';
import 'features/groups/presentation/join_group_screen.dart';
import 'features/profile/application/profile_providers.dart';
import 'features/rides/application/network_status.dart';
import 'features/sharing/application/share_controller.dart';
import 'features/sync/application/sync_controller.dart';
import 'features/tracking/application/tracking_providers.dart';

class RepsiApp extends ConsumerWidget {
  const RepsiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps the upload worker alive for the whole app session; listen (not
    // watch) so sync status changes don't rebuild the router.
    ref.listen(syncControllerProvider, (_, _) {});
    // Opt-in auto-join polls while a ride records, whatever screen is open.
    ref.listen(autoJoinProvider, (_, _) {});
    // Keeps a live link up to date, whatever screen is open.
    ref.listen(shareControllerProvider, (_, _) {});
    ref.listen(rideForegroundProvider, (_, _) {});
    // The profile couldn't load without internet: get it now.
    ref.listen(networkStatusProvider, (_, net) {
      if ((net.value?.online ?? false) &&
          ref.read(myProfileProvider).hasError) {
        ref.invalidate(myProfileProvider);
      }
    });
    // An invite link was opened while the app is in use.
    ref.listen(pendingInviteProvider, (_, code) {
      if (code != null) openPendingInvite(ref);
    });
    return MaterialApp.router(
      title: 'REPSI TRACK',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
