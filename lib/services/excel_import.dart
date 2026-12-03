import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../core/arabic.dart';
import '../data/db.dart';

class ParsedSheet {
  final List<ImportRow> rows;
  final List<String> errors;
  final Map<String, int> groups; // "grade|spec" -> عدد
  ParsedSheet(this.rows, this.errors, this.groups);
}

/// يقرأ ملف إكسيل (أو CSV) بالأعمدة: مسلسل، اسم الطالب، التخصص، الصف الدراسي.
/// يتعرف على صف العناوين تلقائياً، ولو مفيش عناوين بيفترض الترتيب ده.
class ExcelImporter {
  static ParsedSheet parse(Uint8List bytes, String fileName) {
    final tables = <(String, List<List<String>>)>[];
    if (fileName.toLowerCase().endsWith('.csv')) {
      final text = utf8.decode(bytes, allowMalformed: true);
      final rows = const LineSplitter()
          .convert(text)
          .map((l) => l.split(RegExp(r'[,;\t]')).map((e) => e.replaceAll('"', '').trim()).toList())
          .toList();
      tables.add(('', rows));
    } else {
      final excel = Excel.decodeBytes(bytes);
      for (final name in excel.tables.keys) {
        final sheet = excel.tables[name]!;
        final rows = sheet.rows
            .map((r) => r.map((c) => _cellText(c?.value)).toList())
            .toList();
        tables.add((name, rows));
      }
    }

    final out = <ImportRow>[];
    final errors = <String>[];
    for (final (sheetName, rows) in tables) {
      _parseTable(sheetName, rows, out, errors);
    }
    final groups = <String, int>{};
    for (final r in out) {
      final k = '${r.grade}|${r.spec}';
      groups[k] = (groups[k] ?? 0) + 1;
    }
    return ParsedSheet(out, errors, groups);
  }

  static String _cellText(CellValue? v) {
    if (v == null) return '';
    return switch (v) {
      IntCellValue(:final value) => '$value',
      DoubleCellValue(:final value) => value == value.roundToDouble() ? '${value.toInt()}' : '$value',
      _ => v.toString().trim(),
    };
  }

  static bool _has(String h, List<String> keys) {
    final n = Ar.normalize(h);
    return keys.any((k) => n.contains(k));
  }

  static void _parseTable(String sheetName, List<List<String>> rows, List<ImportRow> out, List<String> errors) {
    if (rows.isEmpty) return;
    int? cSerial, cName, cSpec, cGrade;
    var start = 0;
    // البحث عن صف العناوين في أول 15 صف
    for (var i = 0; i < rows.length && i < 15; i++) {
      final r = rows[i];
      final nameIdx = r.indexWhere((h) => _has(h, ['اسم']));
      if (nameIdx < 0) continue;
      cName = nameIdx;
      for (var j = 0; j < r.length; j++) {
        if (j == nameIdx) continue;
        final h = r[j];
        if (h.isEmpty) continue;
        if (cSpec == null && _has(h, ['تخصص', 'شعبه', 'قسم', 'فصل'])) {
          cSpec = j;
        } else if (cGrade == null && _has(h, ['صف', 'سنه', 'فرقه', 'مرحله'])) {
          cGrade = j;
        } else if (cSerial == null && (_has(h, ['مسلسل', 'رقم', 'كود']) || Ar.normalize(h) == 'م')) {
          cSerial = j;
        }
      }
      start = i + 1;
      break;
    }
    if (cName == null) {
      // بدون عناوين: نفترض مسلسل، اسم، تخصص، صف (أو اسم، تخصص، صف)
      final first = rows.firstWhere((r) => r.any((c) => c.isNotEmpty), orElse: () => []);
      final numericFirst = first.isNotEmpty && int.tryParse(Ar.normalize(first[0])) != null;
      if (numericFirst) {
        cSerial = 0;
        cName = 1;
        cSpec = 2;
        cGrade = 3;
      } else {
        cName = 0;
        cSpec = 1;
        cGrade = 2;
      }
    }
    final sheetGrade = Ar.parseGrade(sheetName);
    final label = sheetName.isEmpty ? '' : '[$sheetName] ';
    var autoSerial = 0;
    for (var i = start; i < rows.length; i++) {
      final r = rows[i];
      String at(int? c) => (c != null && c < r.length) ? r[c].trim() : '';
      final name = at(cName).replaceAll(RegExp(r'\s+'), ' ');
      if (name.isEmpty) continue;
      // تخطي صفوف عناوين مكررة
      if (_has(name, ['اسم الطالب'])) continue;
      autoSerial++;
      final specRaw = at(cSpec);
      final spec = specRaw.isEmpty ? (sheetName.isEmpty ? '' : Ar.cleanSpec(sheetName)) : Ar.cleanSpec(specRaw);
      final grade = Ar.parseGrade(at(cGrade)) ?? sheetGrade;
      if (spec.isEmpty || grade == null) {
        errors.add('$labelصف ${i + 1}: "$name" ناقصه ${spec.isEmpty ? 'التخصص' : 'الصف الدراسي'}');
        continue;
      }
      final serial = int.tryParse(Ar.normalize(at(cSerial))) ?? autoSerial;
      out.add(ImportRow(serial, name, spec, grade));
    }
  }

  /// نموذج إكسيل فاضي بالأعمدة المطلوبة.
  static List<int> template() {
    final e = Excel.createExcel();
    final s = e['Sheet1'];
    s.isRTL = true;
    s.appendRow([
      TextCellValue('مسلسل'),
      TextCellValue('اسم الطالب'),
      TextCellValue('التخصص'),
      TextCellValue('الصف الدراسي'),
    ]);
    s.appendRow([IntCellValue(1), TextCellValue('محمد أحمد علي'), TextCellValue('ديزل'), TextCellValue('الأول')]);
    s.appendRow([
      IntCellValue(2),
      TextCellValue('أحمد محمود حسن'),
      TextCellValue('لحام وقطع بالغاز 1'),
      TextCellValue('الثاني')
    ]);
    return e.save()!;
  }
}
