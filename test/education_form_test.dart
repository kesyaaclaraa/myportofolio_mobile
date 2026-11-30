import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_detail_screen.dart';
import 'package:myportofolio_mobile/screens/education_form.dart';
import 'package:myportofolio_mobile/screens/education_list_screen.dart';
import 'package:myportofolio_mobile/screens/login_screen.dart';
import 'package:myportofolio_mobile/screens/menu.dart';
import 'package:myportofolio_mobile/screens/project_form.dart';

import 'helpers.dart';

Map<String, dynamic> educationJson({
  String id = 'e1',
  String institution = 'Universitas Indonesia',
  String program = 'Ilmu Komputer',
  int startYear = 2025,
  int endYear = 2025,
}) => {
  'id': id,
  'institution': institution,
  'program': program,
  'start_year': startYear,
  'end_year': endYear,
};

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Future<void> submit(WidgetTester tester) => tapText(tester, 'Simpan');

Future<void> fill(WidgetTester tester, List<String> values) async {
  final fields = find.byType(TextFormField);
  for (var i = 0; i < values.length; i++) {
    await tester.enterText(fields.at(i), values[i]);
  }
}

Future<void> openDrawer(WidgetTester tester) async {
  tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
  await tester.pumpAndSettle();
}

Future<void> login(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'owner');
  await tester.enterText(fields.at(1), 'secret');
  await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
  await tester.pumpAndSettle();
}

/// Opens the education form through the menu card as a logged-in owner.
Future<FakeBackend> openForm(WidgetTester tester, {int status = 201}) async {
  final backend = FakeBackend(createStatus: status);
  await tester.pumpWidget(backend.app(initialToken: validToken));
  await tapText(tester, 'Tambah Edukasi');
  expect(find.byType(EducationFormPage), findsOneWidget);
  return backend;
}

void main() {
  group('Education model', () {
    test('maps snake_case JSON from EducationSerializer', () {
      final education = Education.fromJson(educationJson(startYear: 2022));
      expect(education.id, 'e1');
      expect(education.startYear, 2022);
      expect(education.endYear, 2025);
      expect(education.period, '2022 – 2025');
    });

    test('toJson uses snake_case and excludes the server-generated id', () {
      const education = Education(
        id: 'e1',
        institution: 'UI',
        program: 'CS',
        startYear: 2025,
        endYear: 2025,
      );
      expect(education.period, '2025');
      expect(education.toJson(), {
        'institution': 'UI',
        'program': 'CS',
        'start_year': 2025,
        'end_year': 2025,
      });
    });
  });

  testWidgets('Education list is public, shows items and opens detail', (
    tester,
  ) async {
    final backend = FakeBackend(
      educations: [
        educationJson(),
        educationJson(
          id: 'e2',
          institution: 'SMA Contoh',
          program: 'IPA',
          startYear: 2022,
        ),
      ],
    );
    await tester.pumpWidget(backend.app());
    await tapText(tester, 'Lihat Edukasi');
    expect(find.byType(EducationListScreen), findsOneWidget);
    expect(find.text('Ilmu Komputer'), findsOneWidget);
    expect(find.text('SMA Contoh\n2022 – 2025'), findsOneWidget);
    expect(backend.requests.single.headers['Authorization'], isNull);

    await tapText(tester, 'IPA');
    expect(find.byType(EducationDetailScreen), findsOneWidget);
    for (final text in ['SMA Contoh', 'IPA', '2022', '2025']) {
      expect(find.text(text), findsWidgets);
    }
    // Guests cannot see the delete action.
    expect(find.byTooltip('Hapus'), findsNothing);
  });

  testWidgets('Education list shows error with retry and empty state', (
    tester,
  ) async {
    final backend = FakeBackend()..failEducationList = true;
    await tester.pumpWidget(backend.app());
    await openDrawer(tester);
    await tapText(tester, 'Education');
    expect(find.textContaining('HTTP 500'), findsOneWidget);

    backend.failEducationList = false;
    await tapText(tester, 'Retry');
    expect(find.text('Belum ada data edukasi.'), findsOneWidget);
    expect(backend.requests, hasLength(2));
  });

  testWidgets('Tambah Edukasi redirects guests to login first', (tester) async {
    await tester.pumpWidget(FakeBackend().app());
    await tapText(tester, 'Tambah Edukasi');
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MyHomePage), findsOneWidget);
    expect(find.byType(EducationFormPage), findsNothing);

    await tapText(tester, 'Tambah Edukasi');
    await login(tester);
    expect(find.byType(EducationFormPage), findsOneWidget);
    // Opened with push, so device back returns to the menu.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MyHomePage), findsOneWidget);
  });

  testWidgets('Shared drawer opens education, projects, and home', (
    tester,
  ) async {
    await tester.pumpWidget(FakeBackend().app(initialToken: validToken));
    await openDrawer(tester);
    await tapText(tester, 'Tambah Edukasi');
    expect(find.byType(EducationFormPage), findsOneWidget);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );
    await openDrawer(tester);
    await tapText(tester, 'Add Project');
    expect(find.byType(ProjectFormPage), findsOneWidget);
    await openDrawer(tester);
    await tapText(tester, 'Home');
    expect(find.byType(MyHomePage), findsOneWidget);
  });

  testWidgets('Rejects missing, whitespace, long names and invalid years', (
    tester,
  ) async {
    final backend = await openForm(tester);
    await submit(tester);
    for (final label in [
      'Nama institusi',
      'Program studi',
      'Tahun mulai',
      'Tahun selesai',
    ]) {
      expect(find.text('$label tidak boleh kosong!'), findsOneWidget);
    }
    await fill(tester, ['x' * 101, '   ', 'abcd', '20.5']);
    await submit(tester);
    expect(find.text('Nama institusi maksimal 100 karakter!'), findsOneWidget);
    expect(find.text('Program studi tidak boleh kosong!'), findsOneWidget);
    expect(
      find.text('Tahun mulai harus berupa 4 digit angka!'),
      findsOneWidget,
    );
    final year = DateTime.now().year;
    await fill(tester, ['Sekolah', 'IPA', '1899', '${year + 1}']);
    await submit(tester);
    expect(
      find.text('Tahun mulai harus antara 1900 dan $year!'),
      findsOneWidget,
    );
    expect(
      find.text('Tahun selesai harus antara 1900 dan $year!'),
      findsOneWidget,
    );
    await fill(tester, ['Sekolah', 'IPA', '2024', '2023']);
    await submit(tester);
    expect(
      find.text('Tahun selesai tidak boleh sebelum tahun mulai!'),
      findsOneWidget,
    );
    expect(backend.requests, isEmpty);
  });

  testWidgets('Valid submission POSTs with token and opens the list', (
    tester,
  ) async {
    final backend = await openForm(tester);
    await fill(tester, [' Sekolah Kesya ', ' IPA ', '2022', '2025']);
    await submit(tester);

    final request = backend.requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/v1/education/');
    expect(request.headers['Authorization'], 'Token $validToken');
    expect(jsonDecode(request.body), {
      'institution': 'Sekolah Kesya',
      'program': 'IPA',
      'start_year': 2022,
      'end_year': 2025,
    });
    for (final text in [
      'Edukasi berhasil ditambahkan!',
      'Institusi: Sekolah Kesya',
      'Program Studi: IPA',
      'Tahun Mulai: 2022',
      'Tahun Selesai: 2025',
    ]) {
      expect(find.text(text), findsOneWidget);
    }

    await tapText(tester, 'Lihat Daftar');
    expect(find.byType(EducationListScreen), findsOneWidget);
    expect(find.text('Sekolah Kesya\n2022 – 2025'), findsOneWidget);
  });

  testWidgets('Form opened from the list refreshes it after saving', (
    tester,
  ) async {
    final backend = FakeBackend();
    await tester.pumpWidget(backend.app(initialToken: validToken));
    await tapText(tester, 'Lihat Edukasi');
    expect(find.text('Belum ada data edukasi.'), findsOneWidget);

    await tapText(tester, 'Tambah');
    await fill(tester, ['UI', 'Ilmu Komputer', '2025', '2025']);
    await submit(tester);
    await tapText(tester, 'Tambah Lagi');
    // "Tambah Lagi" keeps the form open with cleared fields.
    expect(find.byType(EducationFormPage), findsOneWidget);
    for (final editable in tester.widgetList<EditableText>(
      find.byType(EditableText),
    )) {
      expect(editable.controller.text, isEmpty);
    }

    await fill(tester, ['UI', 'Sistem Informasi', '2025', '2025']);
    await submit(tester);
    await tapText(tester, 'Lihat Daftar');
    expect(find.byType(EducationFormPage), findsNothing);
    expect(find.text('Ilmu Komputer'), findsOneWidget);
    expect(find.text('Sistem Informasi'), findsOneWidget);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isTrue,
    );
  });

  testWidgets('Expired token (401) logs out and asks to log in again', (
    tester,
  ) async {
    final backend = FakeBackend();
    await tester.pumpWidget(backend.app(initialToken: 'expired'));
    await tapText(tester, 'Tambah Edukasi');
    await fill(tester, ['UI', 'CS', '2025', '2025']);
    await submit(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Sesi berakhir, silakan login kembali.'), findsOneWidget);

    await login(tester);
    expect(find.byType(EducationFormPage), findsOneWidget);
    await submit(tester);
    expect(find.text('Edukasi berhasil ditambahkan!'), findsOneWidget);
    expect(backend.educations, hasLength(1));
  });

  testWidgets('Non-owner (403) sees an error and stays on the form', (
    tester,
  ) async {
    await openForm(tester, status: 403);
    await fill(tester, ['UI', 'CS', '2025', '2025']);
    await submit(tester);
    expect(
      find.text('Akun ini tidak punya izin menambah edukasi (HTTP 403).'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(EducationFormPage), findsOneWidget);
  });

  testWidgets('Owner deletes an entry from the detail screen', (tester) async {
    final backend = FakeBackend(educations: [educationJson()]);
    await tester.pumpWidget(backend.app(initialToken: validToken));
    await tapText(tester, 'Lihat Edukasi');
    await tapText(tester, 'Ilmu Komputer');

    await tester.tap(find.byTooltip('Hapus'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Batal');
    expect(backend.educations, hasLength(1));

    await tester.tap(find.byTooltip('Hapus'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Hapus');
    final request = backend.requests.singleWhere((r) => r.method == 'DELETE');
    expect(request.url.path, '/api/v1/education/e1/');
    expect(request.headers['Authorization'], 'Token $validToken');
    // The list reloads after the delete.
    expect(backend.requests.last.method, 'GET');
    expect(find.byType(EducationListScreen), findsOneWidget);
    expect(find.text('Belum ada data edukasi.'), findsOneWidget);
    expect(find.text('Edukasi berhasil dihapus.'), findsOneWidget);
  });

  testWidgets('Phone screen with keyboard inset keeps Save reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openForm(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 240);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await fill(tester, ['Sekolah', 'IPA', '2022', '2025']);
    await submit(tester);
    expect(find.text('Edukasi berhasil ditambahkan!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
