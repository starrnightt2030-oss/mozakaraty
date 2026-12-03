// لقطات شاشة للتطبيق ببيانات تجريبية.
// التشغيل: SCREENSHOTS=1 flutter test test/screenshots --update-goldens
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mozakaraty/core/theme.dart';
import 'package:mozakaraty/data/db.dart';
import 'package:mozakaraty/data/models.dart';
import 'package:mozakaraty/services/pdf_reports.dart';
import 'package:mozakaraty/state/app_state.dart';
import 'package:mozakaraty/ui/screens/alerts_screen.dart';
import 'package:mozakaraty/ui/screens/expenses_screen.dart';
import 'package:mozakaraty/ui/screens/group_detail_screen.dart';
import 'package:mozakaraty/ui/screens/home_shell.dart';
import 'package:mozakaraty/ui/screens/lock_screen.dart';
import 'package:mozakaraty/ui/screens/reports_screen.dart';
import 'package:mozakaraty/ui/screens/search_screen.dart';
import 'package:mozakaraty/ui/screens/settings_screen.dart';
import 'package:mozakaraty/ui/screens/student_screen.dart';
import 'package:mozakaraty/ui/screens/subjects_screen.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }

  await load('Cairo', [
    'assets/fonts/Cairo_400Regular.ttf',
    'assets/fonts/Cairo_600SemiBold.ttf',
    'assets/fonts/Cairo_700Bold.ttf',
    'assets/fonts/Cairo_800ExtraBold.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/opt/sdk/flutter';
  await load('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
}

const _first = ['محمد', 'أحمد', 'محمود', 'مصطفى', 'عمر', 'يوسف', 'علي', 'حسن', 'إبراهيم', 'خالد', 'كريم', 'عبدالرحمن', 'زياد', 'مازن', 'إسلام', 'شريف'];
const _last = ['السيد', 'عبدالله', 'حسين', 'الشافعي', 'عطية', 'منصور', 'رمضان', 'سليمان', 'الدسوقي', 'عبدالعزيز', 'فرج', 'النجار'];

Future<AppState> _seed() async {
  final st = AppState();
  final path = await AppDb.instance.path();
  await databaseFactory.deleteDatabase(path);
  await st.init();
  final db = st.db;
  final r = Random(7);
  final rows = <ImportRow>[];
  const y1 = ['بناء سفن', 'لحام وقطع بالغاز 1', 'لحام وقطع بالغاز 2', 'تركيبات خطوط مواسير', 'تركيبات ميكانيكية 1', 'تركيبات كهربية 1', 'تشغيل على الماكينات', 'ديزل'];
  const y2 = ['بناء سفن', 'لحام وقطع بالغاز 1', 'تركيبات كهربية 1', 'ديزل', 'فيبرجلاس'];
  for (final (g, specs) in [(1, y1), (2, y2), (3, y2)]) {
    for (final sp in specs) {
      for (var i = 1; i <= 14; i++) {
        rows.add(ImportRow(i, '${_first[r.nextInt(_first.length)]} ${_first[r.nextInt(_first.length)]} ${_last[r.nextInt(_last.length)]}', sp, g));
      }
    }
  }
  await db.importStudents(rows);
  await st.setTeacherName('محمد الدولي');
  await st.setPin('1234');
  await st.reload();
  final mine = st.allGroups.where((g) => g.grade == 1 && ['ديزل', 'لحام وقطع بالغاز 1', 'تركيبات كهربية 1', 'بناء سفن'].contains(g.spec) || g.grade == 2 && g.spec == 'فيبرجلاس');
  await st.setEnabledGroups(mine.map((e) => e.key).toSet());
  final tid = st.termId!;
  await db.renameTerm(tid, 'الترم الأول 2026/2027');
  final s1 = await db.saveSubject(termId: tid, grade: 1, specs: [], name: 'رسم فني', price: 60);
  final s2 = await db.saveSubject(termId: tid, grade: 1, specs: [], name: 'تكنولوجيا الورش', price: 75);
  final s3 = await db.saveSubject(termId: tid, grade: 1, specs: ['ديزل'], name: 'محركات الديزل', price: 90);
  final s4 = await db.saveSubject(termId: tid, grade: 1, specs: ['لحام وقطع بالغاز 1'], name: 'عمليات اللحام', price: 85);
  await db.saveSubject(termId: tid, grade: 2, specs: ['فيبرجلاس'], name: 'خامات الفيبرجلاس', price: 80);
  await db.addStock(s1, 60, DateTime(2026, 10, 1), 'دفعة أولى');
  await db.addStock(s2, 50, DateTime(2026, 10, 1), '');
  await db.addStock(s3, 14, DateTime(2026, 10, 3), '');
  await db.addStock(s4, 20, DateTime(2026, 10, 3), '');
  await st.reload();
  final now = DateTime(2026, 11, 20, 11);
  for (final s in st.students) {
    final subs = st.subjectsFor(s.student);
    if (subs.isEmpty || r.nextDouble() < 0.18) continue;
    final pick = subs.where((_) => r.nextDouble() < 0.85).toList();
    if (pick.isEmpty) continue;
    final total = pick.fold(0.0, (a, x) => a + x.price);
    final mode = r.nextInt(10);
    final d = now.subtract(Duration(days: r.nextInt(40)));
    await db.book(
      termId: tid,
      studentId: s.student.id,
      subjects: pick,
      received: mode < 6,
      payAmount: mode < 5 ? total : (mode < 8 ? (total / 2).roundToDouble() : 0),
      date: d,
    );
  }
  await db.saveExpense(termId: tid, title: 'تصوير مذكرات', amount: 2400, date: DateTime(2026, 10, 1), grade: 1, note: 'مكتبة النور');
  await db.saveExpense(termId: tid, title: 'تجليد', amount: 450, date: DateTime(2026, 10, 2), grade: 1);
  await db.saveExpense(termId: tid, title: 'تصوير مذكرات', amount: 700, date: DateTime(2026, 10, 5), grade: 2);
  final orphan = st.students.firstWhere((s) => s.student.spec == 'ديزل');
  await db.addDiscount(tid, orphan.student.id, 50, 'يتيم', now);
  await st.reload();
  st.unlock();
  return st;
}

Widget _app(AppState st, Widget home, {ThemeMode mode = ThemeMode.light}) => ChangeNotifierProvider.value(
      value: st,
      child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.build(Brightness.light),
        darkTheme: AppTheme.build(Brightness.dark),
        themeMode: mode,
        home: home,
      ),
    );

void main() {
  final enabled = Platform.environment['SCREENSHOTS'] == '1';
  late AppState st;

  setUpAll(() async {
    if (!enabled) return;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('ar');
    await _loadFonts();
  });

  Future<void> shot(WidgetTester tester, String name, Widget home,
      {ThemeMode mode = ThemeMode.light, Future<void> Function()? act}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    await tester.runAsync(() async {
      await tester.pumpWidget(_app(st, home, mode: mode));
      for (var i = 0; i < 6; i++) {
        await Future.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 300));
      }
      if (act != null) await act();
      for (var i = 0; i < 6; i++) {
        await Future.delayed(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 300));
      }
      // تحميل الصور
      for (final e in find.byType(Image).evaluate()) {
        final img = e.widget as Image;
        await precacheImage(img.image, e);
      }
    });
    await tester.pump(const Duration(seconds: 2));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
  }

  testWidgets('screens', (tester) async {
    await tester.runAsync(() async => st = await _seed());
    await shot(tester, '01_lock', const LockScreen());
    await shot(tester, '02_dashboard', const HomeShell());
    st.balancesVisible = true;
    await shot(tester, '03_dashboard_visible', const HomeShell());
    await shot(tester, '04_dashboard_dark', const HomeShell(), mode: ThemeMode.dark);
    st.balancesVisible = false;
    await shot(tester, '05_search', const SearchScreen(), act: () async {
      await tester.enterText(find.byType(TextField).first, 'محمد');
    });
    final stu = st.students.firstWhere((s) => s.payState == PayState.partial && s.received > 0);
    await shot(tester, '06_student', StudentScreen(studentId: stu.student.id));
    final unbooked = st.students.firstWhere((s) => !s.hasBooking && s.student.spec == 'ديزل');
    await shot(tester, '07_booking', StudentScreen(studentId: unbooked.student.id), act: () async {
      await tester.tap(find.text('حجز مواد'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.text('اختيار الكل'));
    });
    final g = st.myGroups.firstWhere((g) => g.spec == 'ديزل');
    await shot(tester, '08_group', GroupDetailScreen(group: g));
    await shot(tester, '09_group_select', GroupDetailScreen(group: g), act: () async {
      final tiles = find.byType(InkWell);
      await tester.tap(find.byIcon(Icons.checklist_rounded));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.select_all_rounded));
      tiles.evaluate();
    });
    await shot(tester, '10_alerts', const AlertsScreen());
    await shot(tester, '11_stock', const SubjectsScreen(initialTab: 1));
    st.balancesVisible = true;
    await shot(tester, '12_expenses', const ExpensesScreen());
    st.balancesVisible = false;
    await shot(tester, '13_reports', const ReportsScreen());
    await shot(tester, '14_settings', const SettingsScreen());

    // تقارير PDF
    await tester.runAsync(() async {
      final gen = PdfReports(db: st.db, termId: st.termId!, termName: st.term!.name, teacher: st.teacherName, enabled: st.enabledGroups);
      Directory('test/screenshots/out').createSync(recursive: true);
      File('test/screenshots/out/report_group.pdf').writeAsBytesSync(await gen.build(ReportRequest(ReportKind.group, group: g)));
      File('test/screenshots/out/report_all.pdf').writeAsBytesSync(await gen.build(const ReportRequest(ReportKind.all)));
      File('test/screenshots/out/report_debtors.pdf').writeAsBytesSync(await gen.build(const ReportRequest(ReportKind.debtors)));
      File('test/screenshots/out/report_stock.pdf').writeAsBytesSync(await gen.build(const ReportRequest(ReportKind.stockExpenses)));
    });
  }, skip: !enabled);
}
