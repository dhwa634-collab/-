// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المراحل الدراسية المدعومة في التطبيق.
enum AcademicStage {
  primarySixth('السادس الابتدائي'),
  intermediateThird('الثالث المتوسط'),
  sixthScientific('السادس العلمي'),
  sixthLiterary('السادس الأدبي');

  final String label;
  const AcademicStage(this.label);

  static AcademicStage fromStorage(String? value, {String? legacyLabel}) {
    for (final stage in AcademicStage.values) {
      if (stage.name == value) return stage;
    }
    switch (value) {
      case 'preparatorySixth':
        return legacyLabel?.trim() == 'السادس الأدبي'
            ? AcademicStage.sixthLiterary
            : AcademicStage.sixthScientific;
      case 'vocationalThird': return AcademicStage.intermediateThird;
      case 'vocationalSixth': return AcademicStage.sixthScientific;
      default: return fromProfileLabel(legacyLabel);
    }
  }

  static AcademicStage fromProfileLabel(String? value) {
    switch (value?.trim()) {
      case 'السادس الابتدائي': return AcademicStage.primarySixth;
      case 'الثالث المتوسط':
      case 'الثالث المتوسط المهني': return AcademicStage.intermediateThird;
      case 'السادس الأدبي': return AcademicStage.sixthLiterary;
      case 'السادس العلمي':
      case 'السادس الإعدادي':
      case 'السادس المهني': return AcademicStage.sixthScientific;
      default: return AcademicStage.intermediateThird;
    }
  }
}

class StageSubjectInfo {
  final String name;
  final IconData icon;
  final Color color;
  /// صفحة مصدر خارجية أو مسار ملف PDF محلي مضمّن داخل التطبيق.
  final String? resourceUrl;
  final String? assetPath;
  final List<String> additionalAssetPaths;
  final String edition;

  const StageSubjectInfo(
    this.name,
    this.icon,
    this.color, {
    this.resourceUrl,
    this.assetPath,
    this.additionalAssetPaths = const [],
    this.edition = '2026–2027',
  });

  List<String> get assetPaths => [
    if (assetPath != null) assetPath!,
    ...additionalAssetPaths,
  ];

  bool get hasResource =>
      assetPaths.isNotEmpty || (resourceUrl != null && resourceUrl!.startsWith('https://'));

  String get bookmarkKey => resourceUrl ?? assetPath ?? '';
}

const String primaryBooksCatalogUrl =
    'https://iraqedu.net/الكتب-السادس-الابتدائي/';
const String preparatoryBooksCatalogUrl =
    'https://iraqedu.net/كتب-السادس-الاعدادي/';

const List<StageSubjectInfo> sixthPrimarySubjects = [
  StageSubjectInfo('التربية الإسلامية', Icons.mosque_rounded, Color(0xFF16866A),
    assetPath: 'assets/books/islamic.pdf'),
  StageSubjectInfo('اللغة العربية', Icons.menu_book_rounded, Color(0xFFB76E24),
    assetPath: 'assets/books/arabic_reading.pdf',
    additionalAssetPaths: ['assets/books/arabic_grammar.pdf']),
  StageSubjectInfo('اللغة الإنكليزية', Icons.translate_rounded, Color(0xFF5267C9),
    assetPath: 'assets/books/english_student.pdf',
    additionalAssetPaths: ['assets/books/english_activity.pdf']),
  StageSubjectInfo('الرياضيات', Icons.functions_rounded, Color(0xFF7A52C7),
    assetPath: 'assets/books/mathematics.pdf'),
  StageSubjectInfo('العلوم', Icons.science_rounded, Color(0xFF2787B8),
    assetPath: 'assets/books/science.pdf'),
  StageSubjectInfo('الاجتماعيات', Icons.public_rounded, Color(0xFFB65C69),
    assetPath: 'assets/books/social_studies.pdf'),
];

/// الكتب العلمية المتاحة في فهرس الكتب؛ بعض المواد ما زالت معروضة بطبعة 2025–2026.
const List<StageSubjectInfo> sixthScientificSubjects = [
  StageSubjectInfo('التربية الإسلامية', Icons.mosque_rounded, Color(0xFF16866A),
    assetPath: 'assets/books/six_scientific/islamic.pdf'),
  StageSubjectInfo('اللغة العربية', Icons.menu_book_rounded, Color(0xFFB76E24),
    assetPath: 'assets/books/six_scientific/arabic_part1.pdf',
    additionalAssetPaths: [
      'assets/books/six_scientific/arabic_part2.pdf',
    ]),
  StageSubjectInfo('اللغة الإنكليزية', Icons.translate_rounded, Color(0xFF5267C9),
    assetPath: 'assets/books/six_scientific/english_student_part1.pdf',
    additionalAssetPaths: [
      'assets/books/six_scientific/english_student_part2.pdf',
      'assets/books/six_scientific/english_student_part3.pdf',
      'assets/books/six_scientific/english_activity_part1.pdf',
      'assets/books/six_scientific/english_activity_part2.pdf',
    ],
    edition: 'كتاب الطالب والنشاط'),
  StageSubjectInfo('الرياضيات', Icons.functions_rounded, Color(0xFF7A52C7),
    assetPath: 'assets/books/six_scientific/mathematics.pdf'),
  StageSubjectInfo('الفيزياء', Icons.bolt_rounded, Color(0xFFD18A25),
    assetPath: 'assets/books/six_scientific/physics.pdf'),
  StageSubjectInfo('الكيمياء', Icons.science_rounded, Color(0xFF2787B8),
    assetPath: 'assets/books/six_scientific/كتاب الكيمياء السادس العلمي.pdf'),
  StageSubjectInfo('الأحياء', Icons.biotech_rounded, Color(0xFF269B75),
    assetPath: 'assets/books/six_scientific/biology.pdf'),
];

const List<StageSubjectInfo> sixthLiterarySubjects = [
  StageSubjectInfo('التربية الإسلامية', Icons.mosque_rounded, Color(0xFF16866A),
    assetPath: 'assets/books/six_literary/التربية الإسلامية/كتاب الاسلامية السادس الاعدادي.pdf'),
  StageSubjectInfo('اللغة العربية', Icons.menu_book_rounded, Color(0xFFB76E24),
    assetPath: 'assets/books/six_literary/اللغة العربية/كتاب العربي السادس الاعدادي الجزء الاول.pdf',
    additionalAssetPaths: [
      'assets/books/six_literary/اللغة العربية/كتاب العربي السادس الاعدادي الجزء الثاني.pdf',
    ],
    edition: 'الجزآن'),
  StageSubjectInfo('اللغة الإنكليزية', Icons.translate_rounded, Color(0xFF5267C9),
    assetPath: 'assets/books/six_literary/اللغة الإنكليزية/كتاب الطالب السادس الاعدادي_compressed-1-60-1-30.pdf',
    additionalAssetPaths: [
      'assets/books/six_literary/اللغة الإنكليزية/كتاب الطالب السادس الاعدادي_compressed-1-60-31-60.pdf',
      'assets/books/six_literary/اللغة الإنكليزية/كتاب الطالب السادس الاعدادي_compressed-61-119.pdf',
    ],
    edition: 'كتاب الطالب - ثلاثة أجزاء'),
  StageSubjectInfo('الرياضيات', Icons.functions_rounded, Color(0xFF7A52C7),
    assetPath: 'assets/books/six_literary/الرياضيات/كتاب الرياضيات السادس الادبي.pdf'),
  StageSubjectInfo('التاريخ', Icons.history_edu_rounded, Color(0xFF9B6842),
    assetPath: 'assets/books/six_literary/التاريخ/كتاب التاريخ السادس الادبي.pdf'),
  StageSubjectInfo('الجغرافية', Icons.public_rounded, Color(0xFFB65C69),
    assetPath: 'assets/books/six_literary/الجغرافية/كتاب الجغرافية السادس الادبي.pdf'),
  StageSubjectInfo('الاقتصاد', Icons.account_balance_rounded, Color(0xFF268477),
    assetPath: 'assets/books/six_literary/الاقتصاد/كتاب الاقتصاد السادس الادبي.pdf'),
];

const String sixthPrimaryArchiveUrl =
    'https://iraqedu.net/ملزمة-وزاريات-السادس-الابتدائي-طابعي/';
const String sixthPreparatoryArchiveUrl =
    'https://iraqedu.net/وزاريات-السادس-الاعدادي/';
const String sixthPrimaryReviewUrl = 'https://talemiq.com/sdsb6';
const String sixthPreparatoryReviewUrl =
    'https://iraqedu.net/المراجعات-المركزة-السادس-الاعدادي/';

/// يوضح للطالب عند غياب رابط موثوق، دون عرض استثناء تقني.
const String stageContentPendingMessage =
    'لم نعثر بعد على رابط موثوق لهذا المحتوى. يمكنك الرجوع لاحقاً بعد تحديث المصادر.';


/// يحفظ المرحلة الدراسية المختارة ويتيح لبقية الشاشات مراقبتها.
class AcademicStageController {
  AcademicStageController._();

  static const String _storageKey = 'dalilak_selected_academic_stage_v1';
  static final ValueNotifier<AcademicStage> current =
      ValueNotifier<AcademicStage>(AcademicStage.intermediateThird);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final legacyLabel = prefs.getString('dalilak_student_stage_label_v1');
    final stored = prefs.getString(_storageKey) ??
        prefs.getString('dalilak_student_stage_v1');
    current.value = AcademicStage.fromStorage(stored, legacyLabel: legacyLabel);
    await prefs.setString(_storageKey, current.value.name);
    await prefs.setString('dalilak_student_stage_v1', current.value.name);
  }

  static Future<void> select(AcademicStage stage) async {
    current.value = stage;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, stage.name);
  }
}
