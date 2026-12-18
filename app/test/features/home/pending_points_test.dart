import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/core/widgets/map_view.dart';
import 'package:repsi_track/features/home/presentation/home_screen.dart';

void main() {
  Future<void> pumpHome(WidgetTester tester, int pending) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mapTilesEnabledProvider.overrideWithValue(false),
          previewDataProvider.overrideWithValue(false),
          supabaseClientProvider.overrideWithValue(null),
          pendingPointCountProvider.overrideWith((_) => Stream.value(pending)),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('one waiting point reads "1 point"', (tester) async {
    await pumpHome(tester, 1);
    expect(
      find.text('1 point saved on this phone, not uploaded yet'),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('several waiting points read "20 points"', (tester) async {
    await pumpHome(tester, 20);
    expect(
      find.text('20 points saved on this phone, not uploaded yet'),
      findsOneWidget,
    );
    await unmount(tester);
  });
}
