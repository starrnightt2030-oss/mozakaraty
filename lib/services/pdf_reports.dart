import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/arabic.dart';
import '../data/db.dart';
import '../data/models.dart';

enum ReportKind { group, grade, all, debtors, payments, stockExpenses }

class ReportRequest {
  final ReportKind kind;
  final GroupRef? group;
  final int? grade;
  final bool withDetails;
  final DateTime? from;
  final DateTime? to;
  const ReportRequest(this.kind, {this.group, this.grade, this.withDetails = true, this.from, this.to});
}

/// تقارير PDF احترافية بالعربي مع اللوجو.
class PdfReports {
  static const _navy = PdfColor.fromInt(0xFF0B3A8C);
  static const _gold = PdfColor.fromInt(0xFFE9A72B);
  static const _green = PdfColor.fromInt(0xFF1E9E5A);
  static const _red = PdfColor.fromInt(0xFFD64545);
  static const _orange = PdfColor.fromInt(0xFFEF8A17);
  static const _light = PdfColor.fromInt(0xFFF2F5FB);
  static const _greenBg = PdfColor.fromInt(0xFFE3F5EA);
  static const _orangeBg = PdfColor.fromInt(0xFFFFF0DD);

  final AppDb db;
  final int termId;
  final String termName;
  final String teacher;
  final Set<String> enabled;
  PdfReports({required this.db, required this.termId, required this.termName, required this.teacher, required this.enabled});

  late pw.Font _font;
  late pw.Font _bold;
  late pw.MemoryImage _logo;

  Future<void> _load() async {
    _font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo_400Regular.ttf'));
    _bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo_700Bold.ttf'));
    _logo = pw.MemoryImage((await rootBundle.load('assets/images/logo_512.png')).buffer.asUint8List());
  }

  static String title(ReportRequest r) => switch (r.kind) {
        ReportKind.group => 'تقرير مجموعة: ${r.group!.spec} - ${Ar.grade(r.group!.grade)}',
        ReportKind.grade => 'تقرير ${Ar.grade(r.grade!)}',
        ReportKind.all => 'التقرير الشامل لكل المجموعات',
        ReportKind.debtors => 'تقرير المتأخرين في الدفع',
        ReportKind.payments => 'سجل الدفعات والتحصيل',
        ReportKind.stockExpenses => 'تقرير المخزون والمصروفات',
      };

  Future<Uint8List> build(ReportRequest r) async {
    await _load();
    final all = (await db.summaries(termId)).where((s) => enabled.contains(s.student.group.key)).toList();
    final enr = await db.enrollmentsByStudent(termId);
    final subjects = await db.subjects(termId);
    final groups = (await db.allGroups()).where((g) => enabled.contains(g.key)).toList();

    final doc = pw.Document(title: title(r), author: 'مذكراتي');
    final landscape = r.kind == ReportKind.group || r.kind == ReportKind.grade || (r.kind == ReportKind.all && r.withDetails);
    final content = <pw.Widget>[];

    List<StudentSummary> of(GroupRef g) =>
        all.where((s) => s.student.grade == g.grade && s.student.spec == g.spec).toList();

    switch (r.kind) {
      case ReportKind.group:
        content.addAll(_groupSection(r.group!, of(r.group!), enr, subjects, first: true));
      case ReportKind.grade:
        final gs = groups.where((g) => g.grade == r.grade).toList();
        content.add(_summaryTable(gs, of));
        for (final g in gs) {
          content.add(pw.NewPage());
          content.addAll(_groupSection(g, of(g), enr, subjects));
        }
      case ReportKind.all:
        final expenses = await db.expenses(termId);
        content.add(_financeBox(all, expenses.fold(0.0, (a, e) => a + e.amount)));
        content.add(pw.SizedBox(height: 12));
        content.add(_summaryTable(groups, of));
        if (r.withDetails) {
          for (final g in groups) {
            content.add(pw.NewPage());
            content.addAll(_groupSection(g, of(g), enr, subjects));
          }
        }
      case ReportKind.debtors:
        final list = all.where((s) => s.remaining > 0.001).toList()
          ..sort((a, b) {
            final c = a.student.grade.compareTo(b.student.grade);
            if (c != 0) return c;
            final c2 = a.student.spec.compareTo(b.student.spec);
            return c2 != 0 ? c2 : b.remaining.compareTo(a.remaining);
          });
        content.add(_kpis([
          ('عدد الطلاب', '${list.length}'),
          ('إجمالي المتأخرات', Ar.money(list.fold(0.0, (a, s) => a + s.remaining))),
        ]));
        content.add(pw.SizedBox(height: 10));
        content.add(_table(
          ['م', 'اسم الطالب', 'المجموعة', 'المواد', 'المستحق', 'المدفوع', 'الباقي', 'آخر دفع'],
          [
            for (final (i, s) in list.indexed)
              [
                '${i + 1}',
                s.student.name,
                s.student.group.title,
                '${s.booked}',
                Ar.num0(s.due),
                Ar.num0(s.paid),
                Ar.num0(s.remaining),
                Ar.dateOf(s.lastPay) ?? '—',
              ]
          ],
          widths: [3, 18, 14, 5, 7, 7, 7, 8],
          highlight: {6: _red},
        ));
      case ReportKind.payments:
        var pays = await db.payments(termId, limit: 100000);
        if (r.from != null) pays = pays.where((p) => !p.date.isBefore(r.from!)).toList();
        if (r.to != null) pays = pays.where((p) => p.date.isBefore(r.to!.add(const Duration(days: 1)))).toList();
        final byStudent = {for (final s in all) s.student.id: s};
        pays = pays.where((p) => byStudent.containsKey(p.studentId)).toList();
        content.add(_kpis([
          ('عدد الدفعات', '${pays.length}'),
          ('إجمالي المحصّل', Ar.money(pays.fold(0.0, (a, p) => a + p.amount))),
          if (r.from != null || r.to != null)
            ('الفترة', '${r.from == null ? 'البداية' : Ar.date(r.from!)} - ${r.to == null ? 'اليوم' : Ar.date(r.to!)}'),
        ]));
        content.add(pw.SizedBox(height: 10));
        content.add(_table(
          ['م', 'التاريخ', 'اسم الطالب', 'المجموعة', 'المبلغ', 'ملاحظة'],
          [
            for (final (i, p) in pays.indexed)
              [
                '${i + 1}',
                Ar.dateTime(p.date),
                p.studentName ?? '',
                byStudent[p.studentId]?.student.group.title ?? '',
                Ar.num0(p.amount),
                p.note,
              ]
          ],
          widths: [3, 11, 18, 14, 7, 10],
          highlight: {4: _green},
        ));
      case ReportKind.stockExpenses:
        final stock = await db.stock(termId);
        final expenses = await db.expenses(termId);
        content.add(_sectionTitle('مخزون المذكرات'));
        content.add(_table(
          ['المادة', 'الصف', 'التخصصات', 'السعر', 'اتصور', 'محجوز', 'اتسلم', 'في المخزن', 'نواقص'],
          [
            for (final s in stock)
              [
                s.subject.name,
                Ar.gradeShort[s.subject.grade] ?? '',
                s.subject.specs.isEmpty ? 'الكل' : s.subject.specs.join('، '),
                Ar.num0(s.subject.price),
                '${s.printed}',
                '${s.booked}',
                '${s.delivered}',
                '${s.inStock}',
                s.booked > s.printed ? '${s.booked - s.printed}' : '—',
              ]
          ],
          widths: [12, 5, 16, 5, 5, 5, 5, 6, 5],
        ));
        content.add(pw.SizedBox(height: 16));
        content.add(_sectionTitle('المصروفات'));
        final totalExp = expenses.fold(0.0, (a, e) => a + e.amount);
        content.add(_table(
          ['التاريخ', 'البند', 'الصف', 'ملاحظة', 'المبلغ'],
          [
            for (final e in expenses)
              [Ar.date(e.date), e.title, e.grade == null ? 'عام' : Ar.gradeShort[e.grade]!, e.note, Ar.num0(e.amount)],
            ['', 'الإجمالي', '', '', Ar.num0(totalExp)],
          ],
          widths: [8, 16, 6, 16, 8],
        ));
        content.add(pw.SizedBox(height: 16));
        content.add(_financeBox(all, totalExp));
    }

    doc.addPage(pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 22, 24, 22),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: _font, bold: _bold),
      ),
      header: (c) => _header(title(r)),
      footer: (c) => pw.Container(
        alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text('مذكراتي • صفحة ${c.pageNumber} من ${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ),
      build: (c) => content,
    ));
    return doc.save();
  }

  pw.Widget _header(String t) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 12),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.circular(10)),
        child: pw.Row(children: [
          pw.ClipRRect(
              horizontalRadius: 8, verticalRadius: 8, child: pw.Image(_logo, width: 46, height: 46)),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(t, style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold)),
              pw.Text('$termName${teacher.isEmpty ? '' : ' • أ/ $teacher'}',
                  style: const pw.TextStyle(color: _gold, fontSize: 10)),
            ]),
          ),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('تاريخ التقرير', style: const pw.TextStyle(color: PdfColors.grey300, fontSize: 8)),
            pw.Text(Ar.dateTime(DateTime.now()), style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
          ]),
        ]),
      );

  pw.Widget _sectionTitle(String t) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 6, top: 4),
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: const pw.BoxDecoration(border: pw.Border(right: pw.BorderSide(color: _gold, width: 3))),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: _navy)),
      );

  pw.Widget _kpis(List<(String, String)> items) => pw.Row(children: [
        for (final (l, v) in items)
          pw.Expanded(
            child: pw.Container(
              margin: const pw.EdgeInsets.only(left: 6),
              padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              decoration: pw.BoxDecoration(color: _light, borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Column(children: [
                pw.Text(v, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _navy)),
                pw.Text(l, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              ]),
            ),
          ),
      ]);

  pw.Widget _financeBox(List<StudentSummary> all, double expenses) {
    final due = all.fold(0.0, (a, s) => a + s.due);
    final paid = all.fold(0.0, (a, s) => a + s.paid);
    final rem = all.fold(0.0, (a, s) => a + s.remaining);
    final disc = all.fold(0.0, (a, s) => a + s.discount);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      _sectionTitle('الملخص المالي'),
      _kpis([
        ('إجمالي المستحق', Ar.money(due)),
        ('المحصّل', Ar.money(paid)),
        ('المتبقي عند الطلاب', Ar.money(rem)),
        ('الخصومات والإعفاءات', Ar.money(disc)),
        ('المصروفات', Ar.money(expenses)),
        ('صافي الربح', Ar.money(paid - expenses)),
      ]),
    ]);
  }

  pw.Widget _summaryTable(List<GroupRef> gs, List<StudentSummary> Function(GroupRef) of) {
    final rows = <List<String>>[];
    var tStu = 0, tBooked = 0, tPaid = 0, tRcv = 0;
    double tDue = 0, tColl = 0, tRem = 0;
    for (final g in gs) {
      final s = GroupStats.from(g, of(g));
      tStu += s.students;
      tBooked += s.bookedStudents;
      tPaid += s.fullyPaid;
      tRcv += s.fullyReceived;
      tDue += s.due;
      tColl += s.paid;
      tRem += s.remaining;
      rows.add([
        g.spec,
        Ar.gradeShort[g.grade] ?? '',
        '${s.students}',
        '${s.bookedStudents}',
        '${s.fullyPaid}',
        '${s.fullyReceived}',
        Ar.num0(s.due),
        Ar.num0(s.paid),
        Ar.num0(s.remaining),
      ]);
    }
    rows.add(['الإجمالي', '', '$tStu', '$tBooked', '$tPaid', '$tRcv', Ar.num0(tDue), Ar.num0(tColl), Ar.num0(tRem)]);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      _sectionTitle('ملخص المجموعات'),
      _table(['المجموعة', 'الصف', 'الطلاب', 'حجزوا', 'سددوا بالكامل', 'استلموا الكل', 'المستحق', 'المحصّل', 'المتبقي'], rows,
          widths: [16, 5, 5, 5, 7, 7, 8, 8, 8], highlight: {7: _green, 8: _red}, boldLast: true),
    ]);
  }

  List<pw.Widget> _groupSection(GroupRef g, List<StudentSummary> list, Map<int, List<Enrollment>> enr,
      List<Subject> subjects,
      {bool first = false}) {
    final subs = subjects.where((s) => s.appliesTo(g.grade, g.spec)).toList();
    final st = GroupStats.from(g, list);
    final disc = list.fold(0.0, (a, s) => a + s.discount);
    final headers = ['م', 'اسم الطالب', ...subs.map((s) => '${s.name}\n${Ar.num0(s.price)}'), 'المستحق', 'خصم', 'المدفوع', 'الباقي', 'آخر دفع'];
    final rows = <List<pw.Widget>>[];
    for (final s in list) {
      final mine = {for (final e in enr[s.student.id] ?? const <Enrollment>[]) e.subjectId: e};
      rows.add([
        _cell(s.student.serial > 0 ? '${s.student.serial}' : ''),
        _cell(s.student.name, align: pw.TextAlign.right),
        for (final sb in subs)
          () {
            final e = mine[sb.id];
            if (e == null) return _cell('—', color: PdfColors.grey500);
            if (e.received) return _cell('استلم ${Ar.dateShort(e.receivedAt!)}', bg: _greenBg, color: _green);
            return _cell('لم يستلم', bg: _orangeBg, color: _orange);
          }(),
        _cell(s.hasBooking ? Ar.num0(s.due) : '—'),
        _cell(s.discount > 0 ? Ar.num0(s.discount) : '—'),
        _cell(s.hasBooking ? Ar.num0(s.paid) : '—', color: _green),
        _cell(s.hasBooking ? (s.remaining > 0 ? Ar.num0(s.remaining) : 'خالص') : '—',
            color: s.remaining > 0 ? _red : _green, bold: true),
        _cell(Ar.dateOf(s.lastPay) ?? '—'),
      ]);
    }
    final widths = <double>[3, 16, ...subs.map((_) => 7.0), 6, 5, 6, 6, 7];
    return [
      _sectionTitle('${g.spec} • ${Ar.grade(g.grade)}'),
      _kpis([
        ('عدد الطلاب', '${st.students}'),
        ('حجزوا', '${st.bookedStudents}'),
        ('سددوا بالكامل', '${st.fullyPaid}'),
        ('استلموا كل المذكرات', '${st.fullyReceived}'),
        ('المستحق', Ar.money(st.due)),
        ('المحصّل', Ar.money(st.paid)),
        ('المتبقي', Ar.money(st.remaining)),
        if (disc > 0) ('خصومات', Ar.money(disc)),
      ]),
      pw.SizedBox(height: 8),
      if (subs.isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Wrap(spacing: 6, runSpacing: 4, children: [
            for (final sb in subs)
              () {
                final booked = list.where((s) => (enr[s.student.id] ?? []).any((e) => e.subjectId == sb.id)).length;
                final rcv = list
                    .where((s) => (enr[s.student.id] ?? []).any((e) => e.subjectId == sb.id && e.received))
                    .length;
                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300), borderRadius: pw.BorderRadius.circular(6)),
                  child: pw.Text('${sb.name}: حجز $booked • استلم $rcv • لم يستلم ${booked - rcv}',
                      style: const pw.TextStyle(fontSize: 8)),
                );
              }(),
          ]),
        ),
      _widgetTable(headers, rows, widths),
    ];
  }

  pw.Widget _cell(String t,
          {PdfColor? bg, PdfColor? color, bool bold = false, pw.TextAlign align = pw.TextAlign.center}) =>
      pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
        alignment: align == pw.TextAlign.right ? pw.Alignment.centerRight : pw.Alignment.center,
        child: pw.Text(t,
            textAlign: align,
            style: pw.TextStyle(fontSize: 8, color: color, fontWeight: bold ? pw.FontWeight.bold : null)),
      );

  /// الجداول: أول عمود على اليمين.
  pw.Widget _widgetTable(List<String> headers, List<List<pw.Widget>> rows, List<double> widths) {
    final n = headers.length;
    final cw = {for (var i = 0; i < n; i++) i: pw.FlexColumnWidth(widths[i])};
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: cw,
      tableWidth: pw.TableWidth.max,
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: _navy),
          children: [
            for (final h in headers)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                alignment: pw.Alignment.center,
                child: pw.Text(h,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(color: PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold)),
              ),
          ],
        ),
        for (final (i, r) in rows.indexed)
          pw.TableRow(
            decoration: pw.BoxDecoration(color: i.isOdd ? _light : PdfColors.white),
            children: r,
          ),
      ],
    );
  }

  pw.Widget _table(List<String> headers, List<List<String>> rows,
      {required List<double> widths, Map<int, PdfColor> highlight = const {}, bool boldLast = false}) {
    return _widgetTable(headers, [
      for (final (ri, r) in rows.indexed)
        [
          for (final (ci, c) in r.indexed)
            _cell(c,
                color: highlight[ci],
                bold: boldLast && ri == rows.length - 1,
                align: ci == 1 || (ci == 0 && headers[0] != 'م') ? pw.TextAlign.right : pw.TextAlign.center),
        ]
    ], widths);
  }
}
