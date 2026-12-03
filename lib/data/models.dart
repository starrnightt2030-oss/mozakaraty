import 'dart:convert';

import '../core/arabic.dart';

String groupKey(int grade, String spec) => '$grade|$spec';

class GroupRef {
  final int grade;
  final String spec;
  const GroupRef(this.grade, this.spec);
  String get key => groupKey(grade, spec);
  String get title => '$spec - ${Ar.gradeShort[grade] ?? grade}';
  static GroupRef fromKey(String k) {
    final i = k.indexOf('|');
    return GroupRef(int.parse(k.substring(0, i)), k.substring(i + 1));
  }

  @override
  bool operator ==(Object other) => other is GroupRef && other.key == key;
  @override
  int get hashCode => key.hashCode;
}

class Term {
  final int id;
  final String name;
  final DateTime createdAt;
  Term(this.id, this.name, this.createdAt);
  factory Term.fromMap(Map<String, Object?> m) =>
      Term(m['id'] as int, m['name'] as String, DateTime.parse(m['created_at'] as String));
}

class Student {
  final int id;
  final int serial;
  final String name;
  final String spec;
  final int grade;
  final String norm;
  Student({
    required this.id,
    required this.serial,
    required this.name,
    required this.spec,
    required this.grade,
    required this.norm,
  });
  GroupRef get group => GroupRef(grade, spec);
  factory Student.fromMap(Map<String, Object?> m) => Student(
        id: m['id'] as int,
        serial: (m['serial'] as int?) ?? 0,
        name: m['name'] as String,
        spec: m['specialization'] as String,
        grade: m['grade'] as int,
        norm: (m['name_norm'] as String?) ?? Ar.normalize(m['name'] as String),
      );
}

enum PayState { none, paid, partial, unpaid }

enum DeliverState { none, all, partial, nothing }

class StudentSummary {
  final Student student;
  final double total;
  final double paid;
  final double discount;
  final int booked;
  final int received;
  final String? lastPay;
  final String? lastReceive;
  StudentSummary({
    required this.student,
    required this.total,
    required this.paid,
    required this.discount,
    required this.booked,
    required this.received,
    this.lastPay,
    this.lastReceive,
  });

  double get due => (total - discount).clamp(0, double.infinity).toDouble();
  double get remaining => (due - paid).clamp(0, double.infinity).toDouble();
  bool get hasBooking => booked > 0;

  PayState get payState {
    if (!hasBooking) return PayState.none;
    if (remaining <= 0.001) return PayState.paid;
    if (paid > 0 || discount > 0) return PayState.partial;
    return PayState.unpaid;
  }

  DeliverState get deliverState {
    if (!hasBooking) return DeliverState.none;
    if (received >= booked) return DeliverState.all;
    if (received > 0) return DeliverState.partial;
    return DeliverState.nothing;
  }

  factory StudentSummary.fromMap(Map<String, Object?> m) => StudentSummary(
        student: Student.fromMap(m),
        total: ((m['total'] as num?) ?? 0).toDouble(),
        paid: ((m['paid'] as num?) ?? 0).toDouble(),
        discount: ((m['disc'] as num?) ?? 0).toDouble(),
        booked: (m['cnt'] as int?) ?? 0,
        received: (m['rcv'] as int?) ?? 0,
        lastPay: m['last_pay'] as String?,
        lastReceive: m['last_rcv'] as String?,
      );
}

class Subject {
  final int id;
  final int termId;
  final int grade;
  final List<String> specs; // فاضية = كل تخصصات الصف
  final String name;
  final double price;
  Subject({
    required this.id,
    required this.termId,
    required this.grade,
    required this.specs,
    required this.name,
    required this.price,
  });

  bool appliesTo(int g, String spec) => g == grade && (specs.isEmpty || specs.contains(spec));

  String get scopeLabel =>
      '${Ar.grade(grade)} • ${specs.isEmpty ? 'كل التخصصات' : specs.join('، ')}';

  factory Subject.fromMap(Map<String, Object?> m) => Subject(
        id: m['id'] as int,
        termId: m['term_id'] as int,
        grade: m['grade'] as int,
        specs: (jsonDecode((m['specs'] as String?) ?? '[]') as List).cast<String>(),
        name: m['name'] as String,
        price: ((m['price'] as num?) ?? 0).toDouble(),
      );
}

class SubjectStock {
  final Subject subject;
  final int printed;
  final int booked;
  final int delivered;
  SubjectStock(this.subject, this.printed, this.booked, this.delivered);
  int get inStock => printed - delivered;
  bool get low => printed > 0 && inStock <= 5;
}

class Enrollment {
  final int id;
  final int subjectId;
  final String subjectName;
  final double price;
  final DateTime bookedAt;
  final bool received;
  final DateTime? receivedAt;
  Enrollment({
    required this.id,
    required this.subjectId,
    required this.subjectName,
    required this.price,
    required this.bookedAt,
    required this.received,
    this.receivedAt,
  });
  factory Enrollment.fromMap(Map<String, Object?> m) => Enrollment(
        id: m['id'] as int,
        subjectId: m['subject_id'] as int,
        subjectName: (m['subject_name'] as String?) ?? '—',
        price: ((m['price'] as num?) ?? 0).toDouble(),
        bookedAt: DateTime.parse(m['booked_at'] as String),
        received: (m['received'] as int? ?? 0) == 1,
        receivedAt: m['received_at'] == null ? null : DateTime.parse(m['received_at'] as String),
      );
}

class Payment {
  final int id;
  final int studentId;
  final double amount;
  final DateTime date;
  final String note;
  final String? studentName;
  Payment(this.id, this.studentId, this.amount, this.date, this.note, [this.studentName]);
  factory Payment.fromMap(Map<String, Object?> m) => Payment(
        m['id'] as int,
        m['student_id'] as int,
        ((m['amount'] as num?) ?? 0).toDouble(),
        DateTime.parse(m['date'] as String),
        (m['note'] as String?) ?? '',
        m['student_name'] as String?,
      );
}

class Discount {
  final int id;
  final double amount;
  final String reason;
  final DateTime date;
  Discount(this.id, this.amount, this.reason, this.date);
  factory Discount.fromMap(Map<String, Object?> m) => Discount(
        m['id'] as int,
        ((m['amount'] as num?) ?? 0).toDouble(),
        (m['reason'] as String?) ?? '',
        DateTime.parse(m['date'] as String),
      );
}

class Expense {
  final int id;
  final String title;
  final double amount;
  final DateTime date;
  final int? grade;
  final String note;
  Expense(this.id, this.title, this.amount, this.date, this.grade, this.note);
  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        m['id'] as int,
        m['title'] as String,
        ((m['amount'] as num?) ?? 0).toDouble(),
        DateTime.parse(m['date'] as String),
        m['grade'] as int?,
        (m['note'] as String?) ?? '',
      );
}

class StockEntry {
  final int id;
  final int qty;
  final DateTime date;
  final String note;
  StockEntry(this.id, this.qty, this.date, this.note);
  factory StockEntry.fromMap(Map<String, Object?> m) => StockEntry(
        m['id'] as int,
        m['qty'] as int,
        DateTime.parse(m['date'] as String),
        (m['note'] as String?) ?? '',
      );
}

class GroupStats {
  final GroupRef group;
  final int students;
  final int bookedStudents;
  final int fullyPaid;
  final int fullyReceived;
  final double due;
  final double paid;
  GroupStats(this.group, this.students, this.bookedStudents, this.fullyPaid, this.fullyReceived,
      this.due, this.paid);
  double get remaining => (due - paid).clamp(0, double.infinity).toDouble();

  static GroupStats from(GroupRef g, List<StudentSummary> list) {
    var booked = 0, paidAll = 0, rcvAll = 0;
    double due = 0, paid = 0;
    for (final s in list) {
      if (s.hasBooking) booked++;
      if (s.payState == PayState.paid) paidAll++;
      if (s.deliverState == DeliverState.all) rcvAll++;
      due += s.due;
      paid += s.paid;
    }
    return GroupStats(g, list.length, booked, paidAll, rcvAll, due, paid);
  }
}
