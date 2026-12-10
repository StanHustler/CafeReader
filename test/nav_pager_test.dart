import 'dart:io';

import 'package:cafereader/app/app_services.dart';
import 'package:cafereader/app/providers.dart';
import 'package:cafereader/core/database/app_database.dart';
import 'package:cafereader/core/design/app_theme.dart';
import 'package:cafereader/core/util/app_storage.dart';
import 'package:cafereader/domain/lemmatizer/lexicon.dart';
import 'package:cafereader/features/shell/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _previousPager = ValueKey('pager-previous');

Future<void> _pumpShell(WidgetTester tester, {required double width}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  late final Directory temp;
  late final AppDatabase db;
  late final AppServices services;
  await tester.runAsync(() async {
    temp = await Directory.systemTemp.createTemp('cafereader-pager');
    final storage = AppStorage.at(temp);
    await storage.ensureLayout();
    db = AppDatabase.memory();
    services = AppServices(
      database: db,
      storage: storage,
      lexicon: LemmaLexicon(lemmas: const {'word'}),
      deviceId: 'test-device',
    );
  });
  addTearDown(() async {
    await tester.runAsync(() async {
      await db.close();
      if (await temp.exists()) await temp.delete(recursive: true);
    });
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(services)],
      child: MaterialApp(
        theme: CafeTheme.build('light'),
        home: const AppShell(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('the sidebar hosts the pager at its bottom edge', (tester) async {
    await _pumpShell(tester, width: 1200);

    final pager = find.byKey(_previousPager);
    expect(pager, findsOneWidget);
    // The sidebar is 226px wide; the pager lives inside it.
    expect(tester.getCenter(pager).dx, lessThan(226));
    expect(tester.getCenter(pager).dy, greaterThan(600));
    expect(find.text('LIBRARY'), findsOneWidget);

    // Settings itself owns no pager, so the chrome drops it there.
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(_previousPager), findsNothing);

    // A pushed settings sub-page that pages (Dictionary) brings it back.
    await tester.tap(find.text('Dictionary'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(_previousPager), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('the bottom bar hosts the pager right of Settings', (
    tester,
  ) async {
    await _pumpShell(tester, width: 600);

    expect(find.text('LIBRARY'), findsNothing);
    final pager = find.byKey(_previousPager);
    expect(pager, findsOneWidget);

    // The bar is the last 54 logical pixels of the window.
    expect(tester.getCenter(pager).dy, greaterThan(846));
    // Settings is the last destination, and the pager sits after it.
    final settingsIcon = find.byIcon(Icons.tune_outlined);
    expect(settingsIcon, findsOneWidget);
    expect(
      tester.getCenter(pager).dx,
      greaterThan(tester.getCenter(settingsIcon).dx),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
