// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:third_intermediate_iraq/main.dart';
import 'package:third_intermediate_iraq/student_tools.dart';
import 'package:third_intermediate_iraq/exam_archive_data.dart';
import 'package:third_intermediate_iraq/review_quiz.dart';
import 'package:third_intermediate_iraq/academic_stages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase once outside widget-test fake-async zones. Disable
  // token auto-refresh and deep-link handling because this suite uses a
  // local, unauthenticated client and never exercises OAuth.
  setUpAll(() async {
    // Register the SharedPreferences mock before Supabase creates its auth storage.
    // Supabase.initialize reads SharedPreferences during startup in widget tests.
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test-anon-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
        detectSessionInUri: false,
      ),
    );
  });
  test('academic stage choice is saved locally and restored', () async {
    SharedPreferences.setMockInitialValues({});
    await AcademicStageController.load();
    expect(AcademicStageController.current.value,
        AcademicStage.intermediateThird);

    await AcademicStageController.select(AcademicStage.primarySixth);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('dalilak_selected_academic_stage_v1'),
        AcademicStage.primarySixth.name);

    await AcademicStageController.load();
    expect(AcademicStageController.current.value,
        AcademicStage.primarySixth);
    await AcademicStageController.select(AcademicStage.intermediateThird);
  });

  test('new stage catalogs include subject-specific book sources', () {
    expect(sixthPrimarySubjects.map((s) => s.name), containsAll([
      'التربية الإسلامية', 'اللغة العربية', 'اللغة الإنكليزية',
      'الرياضيات', 'العلوم', 'الاجتماعيات',
    ]));
    expect(sixthScientificSubjects.map((s) => s.name), containsAll([
      'التربية الإسلامية', 'اللغة العربية', 'اللغة الإنكليزية',
      'الرياضيات', 'الفيزياء', 'الكيمياء', 'الأحياء',
    ]));
    expect(sixthLiterarySubjects.map((s) => s.name), containsAll([
      'التربية الإسلامية', 'اللغة العربية', 'اللغة الإنكليزية',
      'الرياضيات', 'التاريخ', 'الجغرافية', 'الاقتصاد',
    ]));
    for (final subject in sixthPrimarySubjects) {
      expect(subject.hasResource, isTrue, reason: subject.name);
    }
    for (final subject in sixthScientificSubjects) {
      expect(subject.hasResource, isTrue, reason: subject.name);
    }
    for (final subject in sixthLiterarySubjects) {
      expect(subject.hasResource, isTrue, reason: subject.name);
    }
    expect(sixthPrimaryArchiveUrl, startsWith('https://'));
    expect(sixthPreparatoryArchiveUrl, startsWith('https://'));
    expect(sixthPrimaryReviewUrl, startsWith('https://'));
    expect(sixthPreparatoryReviewUrl, startsWith('https://'));
    expect(subjects, hasLength(6));
    expect(bookSubjects, hasLength(8));
  });

  testWidgets('sixth primary catalog shows its own subjects in a two-column book grid',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: StageCatalogScreen(stage: AcademicStage.primarySixth)),
    ));
    expect(find.text('السادس الابتدائي'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('العلوم'), 180, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('العلوم'), findsOneWidget);
    expect(find.text('الفيزياء'), findsNothing);
    expect(find.byType(GridView), findsOneWidget);
    expect(find.text('صفحة مصدر • 2026–2027'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sixth scientific and literary catalogs show their own books without a branch menu',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: StageCatalogScreen(stage: AcademicStage.sixthScientific)),
    ));
    expect(find.text('السادس العلمي'), findsOneWidget);
    expect(find.text('الفرع الدراسي'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.scrollUntilVisible(find.text('الفيزياء'), 180, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('الفيزياء'), findsOneWidget);
    expect(find.text('التاريخ'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: StageCatalogScreen(stage: AcademicStage.sixthLiterary)),
    ));
    expect(find.text('السادس الأدبي'), findsOneWidget);
    expect(find.text('الفرع الدراسي'), findsNothing);
    await tester.scrollUntilVisible(find.text('التاريخ'), 180, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.text('التاريخ'), findsOneWidget);
    expect(find.text('الفيزياء'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('legacy stage values migrate to the four supported stages', () {
    expect(AcademicStage.fromStorage('preparatorySixth', legacyLabel: 'السادس الأدبي'),
        AcademicStage.sixthLiterary);
    expect(AcademicStage.fromStorage('preparatorySixth', legacyLabel: 'السادس الإعدادي'),
        AcademicStage.sixthScientific);
    expect(AcademicStage.fromStorage('vocationalThird'),
        AcademicStage.intermediateThird);
    expect(AcademicStage.fromStorage('vocationalSixth'),
        AcademicStage.sixthScientific);
  });

  testWidgets('new-stage review and archive screens remain inside the app', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: StageInternalArchiveScreen(
        stage: AcademicStage.primarySixth,
        subjects: sixthPrimarySubjects,
        isReview: true,
      ),
    ));
    expect(find.textContaining('المراجعة المركزة'), findsOneWidget);
    expect(find.text('اللغة العربية'), findsOneWidget);
    await tester.tap(find.text('اللغة العربية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('لا توجد حالياً صور أو ملفات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('new-stage saved book resources are isolated by academic stage', () async {
    SharedPreferences.setMockInitialValues({});
    await StageResourceBookmarks.save(
      AcademicStage.primarySixth, sixthPrimarySubjects.first);
    final primarySaved = await StageResourceBookmarks.load(
      AcademicStage.primarySixth);
    final preparatorySaved = await StageResourceBookmarks.load(
      AcademicStage.sixthScientific);
    expect(primarySaved, hasLength(1));
    expect(primarySaved.single['title'], sixthPrimarySubjects.first.name);
    expect(preparatorySaved, isEmpty);
  });

  test('textbook catalog keeps eight books separate from six exam subjects', () {
    final bookNames = bookSubjects.map((book) => book.name).toSet();
    final examNames = subjects.map((subject) => subject.name).toSet();

    expect(bookSubjects, hasLength(8));
    expect(bookNames, containsAll([
      'اللغة العربية', 'التربية الإسلامية', 'اللغة الإنكليزية',
      'الاجتماعيات', 'الفيزياء', 'الكيمياء', 'الأحياء', 'الرياضيات',
    ]));
    expect(subjects, hasLength(6));
    expect(archiveSubjects, hasLength(7));
    expect(archiveSubjects.map((s) => s.name), contains('الكيمياء'));
    expect(examNames, isNot(contains('الكيمياء')));
    expect(examNames, isNot(contains('التربية الإسلامية')));
    expect(bookSubjects.firstWhere((book) => book.name == 'اللغة الإنكليزية').availableParts, hasLength(2));
    expect(chemistryExams, isNotEmpty);
    expect(unclassifiedExamImages['الكيمياء'], isNotEmpty);

    // جميع الكتب لها مصدر PDF مهيأ داخل فهرس الكتب.
    for (final book in bookSubjects) {
      expect(book.hasPdf, isTrue, reason: book.name);
    }
    expect(
      bookSubjects.firstWhere((book) => book.name == 'اللغة العربية').availableParts,
      hasLength(2),
    );
    expect(
      bookSubjects.firstWhere((book) => book.name == 'اللغة الإنكليزية').hasPdf,
      isTrue,
    );
  });


  testWidgets('home screen loads', (tester) async {
    // Test the Shell directly: StudyApp intentionally routes signed-out users
    // to Google welcome before the authenticated home screen.
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pumpAndSettle();

    // The subjects catalog is intentionally displayed in its own bottom tab,
    // not on the home screen. Keep this test focused on the home screen.
    // Shell uses an IndexedStack, so off-screen tabs are built too.
    // Scope these assertions to the Home tab to avoid matching duplicate
    // labels that legitimately appear in other tabs.
    final home = find.byType(Home);
    expect(home, findsOneWidget);
    expect(find.descendant(
      of: home, matching: find.text('دليلك للنجاح')), findsOneWidget);
    expect(find.descendant(
      of: home, matching: find.text('الثالث المتوسط • العراق')), findsNothing);
    expect(find.descendant(
      of: home, matching: find.text('المساعد الذكي')), findsOneWidget);
    expect(find.descendant(
      of: home, matching: find.text('ابدأ المحادثة الآن')), findsOneWidget);
  });

  testWidgets('subjects catalog scrolls from ministerial archive to review notes', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      home: Catalog(onOpen: (_) {}),
    ));

    expect(find.text('الأسئلة الوزارية للسنين السابقة'), findsOneWidget);
    expect(find.text('كتب المواد الدراسية'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1400));
    await tester.pumpAndSettle();

    expect(find.text('مفكرة المراجعة الخاصة بي'), findsOneWidget);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });


  testWidgets('review quiz explains a wrong answer and reveals the correct one', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: ReviewQuizScreen(stage: AcademicStage.primarySixth),
    ));
    await tester.tap(find.text('اللغة الإنكليزية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unit 1 – My family'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();

    expect(find.text('الإجابة الصحيحة: 12'), findsOneWidget);
    expect(find.textContaining('يذكر النص: I am 12.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('archive search includes chemistry as a separate subject', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ArchiveSearchScreen()));
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    expect(find.text('الكيمياء'), findsWidgets);
  });

  testWidgets('study notes are saved locally for the selected subject', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: StudyNotesScreen()));
    await tester.pumpAndSettle();

    // Notes now use a separate editor with a title and a full body.
    await tester.tap(find.text('ملاحظة جديدة'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'قوانين الفصل الأول');
    await tester.enterText(fields.at(1), 'قانون مهم للمراجعة');
    // The editor's AppBar save action stays visible even when the
    // multiline body field extends below the viewport.
    await tester.tap(find.byTooltip('حفظ'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('dalilak_subject_notes_v2_اللغة العربية');
    expect(saved, isNotNull);
    expect(saved, contains('قوانين الفصل الأول'));
    expect(saved, contains('قانون مهم للمراجعة'));
  });

  testWidgets('saved screen shows a stable empty state and quick navigation', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: Saved()));
    await tester.pumpAndSettle();

    expect(find.text('محفوظاتك بانتظارك'), findsOneWidget);
    expect(find.text('استكشاف المواد'), findsOneWidget);
    expect(find.text('فتح الأرشيف الوزاري'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved screen renders saved items even when the asset is missing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SavedExamsStore.items.value = [
      {'path': 'assets/not_existing_exam.png', 'subject': 'الفيزياء',
       'year': '2025', 'round': 'الدور الأول'},
    ];
    await tester.pumpWidget(const MaterialApp(home: Saved()));
    await tester.pumpAndSettle();

    expect(find.text('أوراقي المحفوظة'), findsOneWidget);
    expect(find.text('الفيزياء'), findsOneWidget);
    expect(tester.takeException(), isNull);
    SavedExamsStore.items.value = [];
  });

  testWidgets('archive search screen loads and shows available archive results', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ArchiveSearchScreen()));
    expect(find.text('البحث في الأرشيف'), findsOneWidget);
    expect(find.textContaining('النتائج:'), findsOneWidget);
    expect(find.text('اللغة العربية'), findsWidgets);
  });

  testWidgets('archive search filters by subject', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ArchiveSearchScreen()));
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفيزياء').last);
    await tester.pumpAndSettle();
    expect(find.text('الفيزياء'), findsWidgets);
    expect(find.text('اللغة العربية'), findsNothing);
  });
}
