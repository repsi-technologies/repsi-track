import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';

enum NotificationKind {
  groupSuggestion(Icons.groups_2_rounded),
  memberJoined(Icons.person_add_alt_1_rounded),
  memberLeft(Icons.person_remove_alt_1_rounded),
  memberOffline(Icons.signal_wifi_off_rounded),
  sos(Icons.sos_rounded),
  rideCompleted(Icons.flag_rounded),
  weeklySummary(Icons.bar_chart_rounded),
  linkOpened(Icons.link_rounded);

  const NotificationKind(this.icon);
  final IconData icon;
}

class AppNotification {
  const AppNotification({
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.unread = false,
  });
  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime at;
  final bool unread;
}

/// Push + in-app notifications arrive with FCM (Stage 7). Dev preview until then.
final notificationsProvider = Provider<List<AppNotification>>((ref) {
  if (!ref.watch(previewDataProvider)) return const [];
  final now = DateTime.now().toUtc();
  return [
    AppNotification(
      kind: NotificationKind.groupSuggestion,
      title: '3 riders heading your way',
      body: 'Riders ~200 m away on MG Road are going the same direction.',
      at: now.subtract(const Duration(minutes: 2)),
      unread: true,
    ),
    AppNotification(
      kind: NotificationKind.memberJoined,
      title: 'Priya joined Sunrise Riders',
      body: 'Your group now has 5 riders.',
      at: now.subtract(const Duration(minutes: 14)),
      unread: true,
    ),
    AppNotification(
      kind: NotificationKind.memberOffline,
      title: 'Meera is offline',
      body: 'Last seen near Brigade Road 3 min ago. Still in the group.',
      at: now.subtract(const Duration(minutes: 18)),
    ),
    AppNotification(
      kind: NotificationKind.rideCompleted,
      title: 'Ride saved',
      body: 'Cubbon Park morning loop, 18.9 km in 52 min.',
      at: now.subtract(const Duration(hours: 5)),
    ),
    AppNotification(
      kind: NotificationKind.linkOpened,
      title: 'Your live link was opened',
      body: 'Someone viewed your shared ride.',
      at: now.subtract(const Duration(hours: 6)),
    ),
    AppNotification(
      kind: NotificationKind.weeklySummary,
      title: 'Your week: 95.9 km',
      body: '5 rides, 642 m climbed. Best week this month.',
      at: now.subtract(const Duration(days: 2)),
    ),
  ];
});
