import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../core/auth.dart';
import '../core/sound.dart';
import '../data/db.dart';
import '../data/models.dart';

/// الحالة العامة للتطبيق: الترم الحالي، المجموعات المختارة، القفل، إظهار الأرصدة، والبيانات المحملة.
class AppState extends ChangeNotifier {
  final AppDb db = AppDb.instance;

  bool ready = false;
  bool hasPin = false;
  bool locked = true;
  bool biometricEnabled = false;
  bool biometricAvailable = false;
  bool balancesVisible = false;
  bool soundsEnabled = true;
  ThemeMode themeMode = ThemeMode.system;
  String teacherName = '';

  List<Term> terms = [];
  int? termId;
  Set<String> enabledGroups = {};
  List<GroupRef> allGroups = [];
  Map<String, int> groupCounts = {};

  /// ملخص كل طلاب المجموعات المختارة في الترم الحالي.
  List<StudentSummary> students = [];
  List<Subject> subjects = [];
  List<SubjectStock> stock = [];
  double expensesTotal = 0;
  int version = 0;

  Term? get term => terms.where((t) => t.id == termId).firstOrNull;
  List<GroupRef> get myGroups => allGroups.where((g) => enabledGroups.contains(g.key)).toList();

  Future<void> init() async {
    await db.open();
    await _loadSettings();
    ready = true;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    hasPin = (await db.getSetting('pin_hash')) != null;
    biometricEnabled = (await db.getSetting('biometric')) == '1';
    soundsEnabled = (await db.getSetting('sounds')) != '0';
    Sfx.enabled = soundsEnabled;
    teacherName = (await db.getSetting('teacher_name')) ?? '';
    themeMode = switch (await db.getSetting('theme')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    biometricAvailable = await Auth.biometricAvailable();
    final groupsJson = await db.getSetting('enabled_groups');
    enabledGroups = groupsJson == null ? {} : (jsonDecode(groupsJson) as List).cast<String>().toSet();
    terms = await db.terms();
    if (terms.isEmpty) {
      final id = await db.addTerm('الترم الأول');
      terms = await db.terms();
      termId = id;
    } else {
      final saved = int.tryParse((await db.getSetting('term_id')) ?? '');
      termId = terms.any((t) => t.id == saved) ? saved : terms.first.id;
    }
    await reload(notify: false);
  }

  /// يعيد تحميل البيانات بعد أي تعديل.
  Future<void> reload({bool notify = true}) async {
    allGroups = await db.allGroups();
    groupCounts = await db.groupCounts();
    final tid = termId;
    if (tid != null) {
      final all = await db.summaries(tid);
      students = all.where((s) => enabledGroups.contains(s.student.group.key)).toList();
      subjects = await db.subjects(tid);
      stock = await db.stock(tid);
      expensesTotal = (await db.expenses(tid)).fold(0.0, (a, e) => a + e.amount);
    }
    version++;
    if (notify) notifyListeners();
  }

  // ---------------- القفل ----------------
  Future<void> setPin(String pin) async {
    final salt = Auth.newSalt();
    await db.setSetting('pin_salt', salt);
    await db.setSetting('pin_hash', Auth.hash(pin, salt));
    hasPin = true;
    notifyListeners();
  }

  Future<bool> checkPin(String pin) async {
    final salt = await db.getSetting('pin_salt') ?? '';
    final h = await db.getSetting('pin_hash');
    return h != null && Auth.hash(pin, salt) == h;
  }

  void unlock() {
    locked = false;
    balancesVisible = false;
    notifyListeners();
  }

  void lock() {
    if (!hasPin) return;
    locked = true;
    balancesVisible = false;
    notifyListeners();
  }

  Future<void> setBiometric(bool v) async {
    biometricEnabled = v;
    await db.setSetting('biometric', v ? '1' : '0');
    notifyListeners();
  }

  void setBalancesVisible(bool v) {
    balancesVisible = v;
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await db.setSetting('theme', m.name);
    notifyListeners();
  }

  Future<void> setSounds(bool v) async {
    soundsEnabled = v;
    Sfx.enabled = v;
    await db.setSetting('sounds', v ? '1' : '0');
    notifyListeners();
  }

  Future<void> setTeacherName(String v) async {
    teacherName = v.trim();
    await db.setSetting('teacher_name', teacherName);
    notifyListeners();
  }

  // ---------------- الترمات والمجموعات ----------------
  Future<void> selectTerm(int id) async {
    termId = id;
    await db.setSetting('term_id', '$id');
    await reload();
  }

  Future<void> refreshTerms() async {
    terms = await db.terms();
    if (!terms.any((t) => t.id == termId) && terms.isNotEmpty) {
      await selectTerm(terms.first.id);
    } else {
      await reload();
    }
  }

  Future<void> setEnabledGroups(Set<String> keys) async {
    enabledGroups = keys;
    await db.setSetting('enabled_groups', jsonEncode(keys.toList()));
    await reload();
  }

  List<Subject> subjectsFor(Student s) =>
      subjects.where((sb) => sb.appliesTo(s.grade, s.spec)).toList();

  List<StudentSummary> groupStudents(GroupRef g) =>
      students.where((s) => s.student.grade == g.grade && s.student.spec == g.spec).toList();

  // ---------------- أرقام اللوحة الرئيسية ----------------
  double get totalDue => students.fold(0.0, (a, s) => a + s.due);
  double get totalPaid => students.fold(0.0, (a, s) => a + s.paid);
  double get totalRemaining => students.fold(0.0, (a, s) => a + s.remaining);
  double get totalDiscount => students.fold(0.0, (a, s) => a + s.discount);
  double get profit => totalPaid - expensesTotal;
  int get bookedCount => students.where((s) => s.hasBooking).length;

  List<StudentSummary> get debtors =>
      students.where((s) => s.remaining > 0.001).toList()..sort((a, b) => b.remaining.compareTo(a.remaining));
  List<StudentSummary> get notReceived =>
      students.where((s) => s.hasBooking && s.received < s.booked).toList();
  List<SubjectStock> get lowStock => stock.where((s) => s.low).toList();
  int get alertsCount =>
      {...debtors.map((e) => e.student.id), ...notReceived.map((e) => e.student.id)}.length + lowStock.length;

  Future<void> resetAll() async {
    await db.wipe();
    hasPin = false;
    locked = true;
    balancesVisible = false;
    enabledGroups = {};
    await _loadSettings();
    notifyListeners();
  }

  Future<void> afterRestore() async {
    await _loadSettings();
    notifyListeners();
  }
}
