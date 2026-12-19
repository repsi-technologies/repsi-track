import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/router.dart';
import 'core/theme/app_theme.dart';
import 'features/groups/application/auto_join_controller.dart';
import 'features/sharing/application/share_controller.dart';
import 'features/sync/application/sync_controller.dart';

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
    return MaterialApp.router(
      title: 'REPSI TRACK',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
