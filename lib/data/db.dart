import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/arabic.dart';
import 'models.dart';

/// قاعدة البيانات المحلية للتطبيق (SQLite) وكل العمليات عليها.
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();
  static const fileName = 'mozakaraty.db';
  static const _version = 1;

  Database? _db;
  Database get db => _db!;

  Future<String> path() async => p.join(await getDatabasesPath(), fileName);

  Future<void> open() async {
    _db = await openDatabase(
      await path(),
      version: _version,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) async {
        final b = d.batch();
        b.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)');
        b.execute('CREATE TABLE terms (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, created_at TEXT NOT NULL)');
        b.execute('''CREATE TABLE students (
          id INTEGER PRIMARY KEY AUTOINCREMENT, serial INTEGER, name TEXT NOT NULL, name_norm TEXT NOT NULL,
          specialization TEXT NOT NULL, grade INTEGER NOT NULL, created_at TEXT NOT NULL)''');
        b.execute('CREATE INDEX idx_students_group ON students(grade, specialization)');
        b.execute('''CREATE TABLE subjects (
          id INTEGER PRIMARY KEY AUTOINCREMENT, term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
          grade INTEGER NOT NULL, specs TEXT NOT NULL DEFAULT '[]', name TEXT NOT NULL, price REAL NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL)''');
        b.execute('''CREATE TABLE stock (
          id INTEGER PRIMARY KEY AUTOINCREMENT, subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
          qty INTEGER NOT NULL, date TEXT NOT NULL, note TEXT)''');
        b.execute('''CREATE TABLE enrollments (
          id INTEGER PRIMARY KEY AUTOINCREMENT, term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
          student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
          subject_id INTEGER NOT NULL REFERENCES subjects(id) ON DELETE CASCADE,
          price REAL NOT NULL, booked_at TEXT NOT NULL, received INTEGER NOT NULL DEFAULT 0, received_at TEXT,
          UNIQUE(term_id, student_id, subject_id))''');
        b.execute('CREATE INDEX idx_enr_student ON enrollments(term_id, student_id)');
        b.execute('''CREATE TABLE payments (
          id INTEGER PRIMARY KEY AUTOINCREMENT, term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
          student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
          amount REAL NOT NULL, date TEXT NOT NULL, note TEXT)''');
        b.execute('CREATE INDEX idx_pay_student ON payments(term_id, student_id)');
        b.execute('''CREATE TABLE discounts (
          id INTEGER PRIMARY KEY AUTOINCREMENT, term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
          student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
          amount REAL NOT NULL, reason TEXT NOT NULL, date TEXT NOT NULL)''');
        b.execute('''CREATE TABLE expenses (
          id INTEGER PRIMARY KEY AUTOINCREMENT, term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
          title TEXT NOT NULL, amount REAL NOT NULL, date TEXT NOT NULL, grade INTEGER, note TEXT)''');
        await b.commit(noResult: true);
      },
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// يتأكد إن الملف قاعدة بيانات مذكراتي صالحة.
  static Future<bool> isValidBackup(String file) async {
    Database? d;
    try {
      d = await openDatabase(file, readOnly: true, singleInstance: false);
      final t = await d.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
      final names = t.map((e) => e['name']).toSet();
      return names.containsAll(['students', 'enrollments', 'payments', 'terms', 'settings']);
    } catch (_) {
      return false;
    } finally {
      await d?.close();
    }
  }

  Future<void> replaceWith(String file) async {
    final target = await path();
    await close();
    await File(file).copy(target);
    await open();
  }

  Future<void> wipe() async {
    final target = await path();
    await close();
    await deleteDatabase(target);
    await open();
  }

  static String now() => DateTime.now().toIso8601String();

  // ---------------- الإعدادات ----------------
  Future<String?> getSetting(String key) async {
    final r = await db.query('settings', where: 'key=?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setSetting(String key, String? value) => db.insert(
      'settings', {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------------- الترمات ----------------
  Future<List<Term>> terms() async =>
      (await db.query('terms', orderBy: 'id DESC')).map(Term.fromMap).toList();

  Future<int> addTerm(String name, {int? copySubjectsFrom}) async {
    return db.transaction((tx) async {
      final id = await tx.insert('terms', {'name': name, 'created_at': now()});
      if (copySubjectsFrom != null) {
        final subs = await tx.query('subjects', where: 'term_id=?', whereArgs: [copySubjectsFrom]);
        for (final s in subs) {
          await tx.insert('subjects', {
            'term_id': id,
            'grade': s['grade'],
            'specs': s['specs'],
            'name': s['name'],
            'price': s['price'],
            'created_at': now(),
          });
        }
      }
      return id;
    });
  }

  Future<void> renameTerm(int id, String name) =>
      db.update('terms', {'name': name}, where: 'id=?', whereArgs: [id]);

  Future<void> deleteTerm(int id) => db.delete('terms', where: 'id=?', whereArgs: [id]);

  // ---------------- الطلاب ----------------
  Future<List<GroupRef>> allGroups() async {
    final r = await db.rawQuery(
        'SELECT grade, specialization, COUNT(*) c FROM students GROUP BY grade, specialization ORDER BY grade, specialization');
    return r.map((m) => GroupRef(m['grade'] as int, m['specialization'] as String)).toList();
  }

  Future<Map<String, int>> groupCounts() async {
    final r = await db.rawQuery(
        'SELECT grade, specialization, COUNT(*) c FROM students GROUP BY grade, specialization');
    return {for (final m in r) groupKey(m['grade'] as int, m['specialization'] as String): m['c'] as int};
  }

  Future<int> studentsCount() async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM students')) ?? 0;

  Future<int> addStudent(String name, String spec, int grade, {int? serial}) async {
    final s = serial ??
        ((Sqflite.firstIntValue(await db.rawQuery(
                    'SELECT MAX(serial) FROM students WHERE grade=? AND specialization=?', [grade, spec])) ??
                0) +
            1);
    return db.insert('students', {
      'serial': s,
      'name': name.trim(),
      'name_norm': Ar.normalize(name),
      'specialization': spec,
      'grade': grade,
      'created_at': now(),
    });
  }

  Future<void> updateStudent(int id, String name, String spec, int grade) => db.update(
      'students',
      {'name': name.trim(), 'name_norm': Ar.normalize(name), 'specialization': spec, 'grade': grade},
      where: 'id=?',
      whereArgs: [id]);

  Future<void> deleteStudent(int id) => db.delete('students', where: 'id=?', whereArgs: [id]);

  /// استيراد قائمة طلاب: لو الطالب موجود (نفس الاسم والصف والتخصص) يتحدث المسلسل بس.
  Future<({int added, int updated})> importStudents(List<ImportRow> rows) async {
    var added = 0, updated = 0;
    await db.transaction((tx) async {
      final existing = <String, int>{};
      for (final m in await tx.query('students', columns: ['id', 'name_norm', 'grade', 'specialization'])) {
        existing['${m['name_norm']}|${m['grade']}|${m['specialization']}'] = m['id'] as int;
      }
      final b = tx.batch();
      for (final r in rows) {
        final norm = Ar.normalize(r.name);
        final k = '$norm|${r.grade}|${r.spec}';
        final id = existing[k];
        if (id != null) {
          b.update('students', {'serial': r.serial}, where: 'id=?', whereArgs: [id]);
          updated++;
        } else {
          b.insert('students', {
            'serial': r.serial,
            'name': r.name,
            'name_norm': norm,
            'specialization': r.spec,
            'grade': r.grade,
            'created_at': now(),
          });
          existing[k] = -1;
          added++;
        }
      }
      await b.commit(noResult: true);
    });
    return (added: added, updated: updated);
  }

  static const _summarySql = '''
    SELECT s.*,
      (SELECT IFNULL(SUM(e.price),0) FROM enrollments e WHERE e.student_id=s.id AND e.term_id=?1) total,
      (SELECT COUNT(*) FROM enrollments e WHERE e.student_id=s.id AND e.term_id=?1) cnt,
      (SELECT IFNULL(SUM(e.received),0) FROM enrollments e WHERE e.student_id=s.id AND e.term_id=?1) rcv,
      (SELECT MAX(e.received_at) FROM enrollments e WHERE e.student_id=s.id AND e.term_id=?1) last_rcv,
      (SELECT IFNULL(SUM(p.amount),0) FROM payments p WHERE p.student_id=s.id AND p.term_id=?1) paid,
      (SELECT MAX(p.date) FROM payments p WHERE p.student_id=s.id AND p.term_id=?1) last_pay,
      (SELECT IFNULL(SUM(d.amount),0) FROM discounts d WHERE d.student_id=s.id AND d.term_id=?1) disc
    FROM students s''';

  Future<List<StudentSummary>> summaries(int termId, {GroupRef? group, int? studentId}) async {
    final where = <String>[];
    final args = <Object>[termId];
    if (group != null) {
      where.add('s.grade=?2 AND s.specialization=?3');
      args.addAll([group.grade, group.spec]);
    }
    if (studentId != null) {
      where.add('s.id=?${args.length + 1}');
      args.add(studentId);
    }
    final sql = '$_summarySql${where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}'} ORDER BY s.grade, s.specialization, s.serial, s.name';
    final r = await db.rawQuery(sql, args);
    return r.map(StudentSummary.fromMap).toList();
  }

  Future<StudentSummary?> summary(int termId, int studentId) async {
    final l = await summaries(termId, studentId: studentId);
    return l.isEmpty ? null : l.first;
  }

  // ---------------- المواد والمخزون ----------------
  Future<List<Subject>> subjects(int termId) async => (await db.query('subjects',
          where: 'term_id=?', whereArgs: [termId], orderBy: 'grade, name'))
      .map(Subject.fromMap)
      .toList();

  Future<int> saveSubject(
      {int? id, required int termId, required int grade, required List<String> specs, required String name, required double price}) async {
    final data = {
      'term_id': termId,
      'grade': grade,
      'specs': jsonEncode(specs),
      'name': name.trim(),
      'price': price,
    };
    if (id == null) {
      return db.insert('subjects', {...data, 'created_at': now()});
    }
    await db.update('subjects', data, where: 'id=?', whereArgs: [id]);
    return id;
  }

  Future<void> repriceEnrollments(int subjectId, double price) =>
      db.update('enrollments', {'price': price}, where: 'subject_id=?', whereArgs: [subjectId]);

  Future<void> deleteSubject(int id) => db.delete('subjects', where: 'id=?', whereArgs: [id]);

  Future<int> subjectUsage(int id) async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM enrollments WHERE subject_id=?', [id])) ?? 0;

  Future<List<SubjectStock>> stock(int termId) async {
    final subs = await subjects(termId);
    final r = await db.rawQuery('''
      SELECT sb.id,
        (SELECT IFNULL(SUM(qty),0) FROM stock st WHERE st.subject_id=sb.id) printed,
        (SELECT COUNT(*) FROM enrollments e WHERE e.subject_id=sb.id) booked,
        (SELECT IFNULL(SUM(received),0) FROM enrollments e WHERE e.subject_id=sb.id) delivered
      FROM subjects sb WHERE sb.term_id=?''', [termId]);
    final byId = {for (final m in r) m['id'] as int: m};
    return [
      for (final s in subs)
        SubjectStock(s, (byId[s.id]?['printed'] as int?) ?? 0, (byId[s.id]?['booked'] as int?) ?? 0,
            (byId[s.id]?['delivered'] as int?) ?? 0)
    ];
  }

  Future<List<StockEntry>> stockEntries(int subjectId) async => (await db.query('stock',
          where: 'subject_id=?', whereArgs: [subjectId], orderBy: 'date DESC'))
      .map(StockEntry.fromMap)
      .toList();

  Future<void> addStock(int subjectId, int qty, DateTime date, String note) => db.insert(
      'stock', {'subject_id': subjectId, 'qty': qty, 'date': date.toIso8601String(), 'note': note});

  Future<void> deleteStock(int id) => db.delete('stock', where: 'id=?', whereArgs: [id]);

  // ---------------- الحجز والاستلام ----------------
  Future<List<Enrollment>> enrollments(int termId, int studentId) async => (await db.rawQuery('''
      SELECT e.*, sb.name subject_name FROM enrollments e JOIN subjects sb ON sb.id=e.subject_id
      WHERE e.term_id=? AND e.student_id=? ORDER BY sb.name''', [termId, studentId]))
      .map(Enrollment.fromMap)
      .toList();

  /// كل الحجوزات في الترم مجمعة لكل طالب (للتقارير والإجراءات الجماعية).
  Future<Map<int, List<Enrollment>>> enrollmentsByStudent(int termId) async {
    final r = await db.rawQuery('''
      SELECT e.*, sb.name subject_name FROM enrollments e JOIN subjects sb ON sb.id=e.subject_id
      WHERE e.term_id=? ORDER BY sb.name''', [termId]);
    final map = <int, List<Enrollment>>{};
    for (final m in r) {
      map.putIfAbsent(m['student_id'] as int, () => []).add(Enrollment.fromMap(m));
    }
    return map;
  }

  /// حجز مواد لطالب: يرجع عدد المواد الجديدة.
  Future<int> book({
    required int termId,
    required int studentId,
    required List<Subject> subjects,
    required bool received,
    double payAmount = 0,
    String payNote = '',
    DateTime? date,
  }) async {
    final when = (date ?? DateTime.now()).toIso8601String();
    var n = 0;
    await db.transaction((tx) async {
      for (final s in subjects) {
        final id = await tx.insert(
            'enrollments',
            {
              'term_id': termId,
              'student_id': studentId,
              'subject_id': s.id,
              'price': s.price,
              'booked_at': when,
              'received': received ? 1 : 0,
              'received_at': received ? when : null,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore);
        if (id > 0) n++;
      }
      if (payAmount > 0) {
        await tx.insert('payments',
            {'term_id': termId, 'student_id': studentId, 'amount': payAmount, 'date': when, 'note': payNote});
      }
    });
    return n;
  }

  Future<void> setReceived(List<int> enrollmentIds, bool received, {DateTime? date}) async {
    if (enrollmentIds.isEmpty) return;
    final when = (date ?? DateTime.now()).toIso8601String();
    final q = List.filled(enrollmentIds.length, '?').join(',');
    await db.rawUpdate(
        'UPDATE enrollments SET received=?, received_at=? WHERE id IN ($q) AND received<>?',
        [received ? 1 : 0, received ? when : null, ...enrollmentIds, received ? 1 : 0]);
  }

  Future<void> deleteEnrollment(int id) => db.delete('enrollments', where: 'id=?', whereArgs: [id]);

  // ---------------- الدفعات والخصومات ----------------
  Future<void> addPayment(int termId, int studentId, double amount, DateTime date, String note) =>
      db.insert('payments', {
        'term_id': termId,
        'student_id': studentId,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
      });

  Future<void> deletePayment(int id) => db.delete('payments', where: 'id=?', whereArgs: [id]);

  Future<List<Payment>> payments(int termId, {int? studentId, int limit = 1000}) async {
    final r = await db.rawQuery('''
      SELECT p.*, s.name student_name FROM payments p JOIN students s ON s.id=p.student_id
      WHERE p.term_id=? ${studentId != null ? 'AND p.student_id=?' : ''}
      ORDER BY p.date DESC LIMIT $limit''', [termId, if (studentId != null) studentId]);
    return r.map(Payment.fromMap).toList();
  }

  Future<void> addDiscount(int termId, int studentId, double amount, String reason, DateTime date) =>
      db.insert('discounts', {
        'term_id': termId,
        'student_id': studentId,
        'amount': amount,
        'reason': reason,
        'date': date.toIso8601String(),
      });

  Future<void> deleteDiscount(int id) => db.delete('discounts', where: 'id=?', whereArgs: [id]);

  Future<List<Discount>> discounts(int termId, int studentId) async => (await db.query('discounts',
          where: 'term_id=? AND student_id=?', whereArgs: [termId, studentId], orderBy: 'date DESC'))
      .map(Discount.fromMap)
      .toList();

  // ---------------- المصروفات ----------------
  Future<List<Expense>> expenses(int termId) async => (await db.query('expenses',
          where: 'term_id=?', whereArgs: [termId], orderBy: 'date DESC'))
      .map(Expense.fromMap)
      .toList();

  Future<void> saveExpense(
      {int? id, required int termId, required String title, required double amount, required DateTime date, int? grade, String note = ''}) async {
    final data = {
      'term_id': termId,
      'title': title.trim(),
      'amount': amount,
      'date': date.toIso8601String(),
      'grade': grade,
      'note': note,
    };
    if (id == null) {
      await db.insert('expenses', data);
    } else {
      await db.update('expenses', data, where: 'id=?', whereArgs: [id]);
    }
  }

  Future<void> deleteExpense(int id) => db.delete('expenses', where: 'id=?', whereArgs: [id]);
}

class ImportRow {
  final int serial;
  final String name;
  final String spec;
  final int grade;
  ImportRow(this.serial, this.name, this.spec, this.grade);
}
