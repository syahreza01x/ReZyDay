import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rezyday/data/agenda_store.dart';
import 'package:rezyday/data/app_database.dart';
import 'package:rezyday/data/calendar_bridge.dart';
import 'package:rezyday/main.dart';
import 'package:rezyday/models/agenda_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockCalendarBridge extends CalendarBridge {
  @override
  bool get isSupported => false;

  @override
  Future<bool> hasPermission() async => false;
}

void main() {
  sqfliteFfiInit();

  Future<(AppDatabase, AgendaStore)> createTestStore() async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfiNoIsolate,
    );
    final store = AgendaStore(
      database: db,
      calendarBridge: _MockCalendarBridge(),
    );
    await store.initialize();
    return (db, store);
  }

  testWidgets('ReZyDay navigation, theme toggle, and quick-add flows work',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final (db, store) = await createTestStore();
    addTearDown(() async => db.close());

    await tester.pumpWidget(ReZyDayApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('ReZyDay'), findsOneWidget);
    expect(find.text('P3R'), findsOneWidget);

    // Toggle theme P3R -> P5R through full diagonal wipe animation.
    await tester.tap(find.text('P3R'));
    await tester.pumpAndSettle();
    expect(store.themePreset, PersonaThemePreset.shibuya);
    expect(find.text('P5R'), findsOneWidget);

    // Open Quick Add sheet and create a Daily Note.
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Cepat'), findsOneWidget);

    await tester.tap(find.text('Catatan Harian').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Judul (opsional)'),
      'Catatan Pertama',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Isi Catatan'),
      'Testing ReZyDay dengan tema Persona!',
    );
    await tester.tap(find.text('Simpan Catatan'));
    await tester.pumpAndSettle();

    // Add a Task via Quick Add.
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tugas Harian'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nama Tugas'),
      'Review jadwal kuliah',
    );
    await tester.tap(find.text('Tambah Tugas'));
    await tester.pumpAndSettle();
    expect(store.tasks.length, 1);

    // Add a local Event via Quick Add.
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwal Baru'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Judul Jadwal'),
      'Kelas Algoritma',
    );
    await tester.tap(find.text('Simpan Jadwal'));
    await tester.pumpAndSettle();
    expect(store.events.length, 1);
    expect(find.text('Kelas Algoritma'), findsOneWidget);

    // Switch to Calendar tab.
    await tester.tap(find.text('Kalender'));
    await tester.pumpAndSettle();
    expect(find.text('Kelas Algoritma'), findsOneWidget);

    // Switch to Journal tab and verify note is listed & searchable.
    await tester.tap(find.text('Catatan').last);
    await tester.pumpAndSettle();
    expect(find.text('Catatan & Tugas'), findsOneWidget);
    expect(find.text('Catatan Pertama'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'tidakada123');
    await tester.pumpAndSettle();
    expect(find.text('Catatan tidak ditemukan'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Catatan Pertama'), findsOneWidget);

    // Switch to Semua Tugas segment and toggle completion.
    await tester.tap(find.text('Semua Tugas'));
    await tester.pumpAndSettle();
    expect(find.text('Review jadwal kuliah'), findsOneWidget);
    await tester.tap(find.byTooltip('Tandai selesai'));
    await tester.pumpAndSettle();
    expect(store.tasks.first.isCompleted, isTrue);
  });

  testWidgets('1.35x text scale & reduced motion toggle have no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375 * 2, 740 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final (db, store) = await createTestStore();
    addTearDown(() async => db.close());

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 740),
          textScaler: TextScaler.linear(1.35),
          disableAnimations: true,
        ),
        child: ReZyDayApp(store: store),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('P3R'));
    await tester.pump();
    expect(store.themePreset, PersonaThemePreset.shibuya);
  });
}
