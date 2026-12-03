import 'package:intl/intl.dart';

/// أدوات النصوص العربية: توحيد الحروف للبحث، أسماء الصفوف، تنسيق المبالغ والتواريخ.
class Ar {
  static const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

  /// توحيد النص للبحث والمقارنة: يشيل التشكيل والتطويل ويوحد الألف والياء والتاء المربوطة.
  static String normalize(String input) {
    var s = input.trim().toLowerCase();
    final b = StringBuffer();
    for (final r in s.runes) {
      var ch = String.fromCharCode(r);
      final ai = _arabicDigits.indexOf(ch);
      if (ai >= 0) ch = '$ai';
      final pi = _persianDigits.indexOf(ch);
      if (pi >= 0) ch = '$pi';
      // التشكيل والتطويل
      if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || r == 0x0640) continue;
      switch (ch) {
        case 'أ':
        case 'إ':
        case 'آ':
        case 'ٱ':
          ch = 'ا';
          break;
        case 'ى':
        case 'ئ':
          ch = 'ي';
          break;
        case 'ة':
          ch = 'ه';
          break;
        case 'ؤ':
          ch = 'و';
          break;
      }
      b.write(ch);
    }
    return b
        .toString()
        .replaceAll(RegExp(r'[^\w\u0600-\u06FF\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        // "عبد الرحمن" = "عبدالرحمن" و "ابو بكر" = "ابوبكر"
        .replaceAllMapped(RegExp(r'(^| )(عبد|ابو) '), (m) => '${m[1]}${m[2]}')
        .trim();
  }

  static int _lev(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static String _stripAl(String w) => w.length > 4 && w.startsWith('ال') ? w.substring(2) : w;

  /// بحث مرن للصوت: يقيس قد إيه الكلام اللي اتقال قريب من اسم الطالب.
  /// يرجع 0 لو مش متطابق، وكل ما الرقم يكبر يبقى أقرب.
  static double fuzzyScore(String normalizedName, String query) {
    final q = normalize(query).split(' ').where((t) => t.length >= 2).toList();
    if (q.isEmpty) return 0;
    final words = normalizedName.split(' ');
    var score = 0.0;
    var matched = 0;
    for (var qi = 0; qi < q.length; qi++) {
      final t = _stripAl(q[qi]);
      var best = 0.0;
      for (var wi = 0; wi < words.length; wi++) {
        final w = _stripAl(words[wi]);
        double s;
        if (w == t) {
          s = 1;
        } else if (w.startsWith(t) && t.length >= 3) {
          s = 0.85;
        } else {
          final d = _lev(w, t);
          final allowed = t.length >= 7 ? 2 : (t.length >= 3 ? 1 : 0);
          s = d <= allowed ? 0.7 : 0;
        }
        // ترتيب الكلمات زي ترتيب الاسم = أفضل
        if (s > 0 && wi == qi) s += 0.1;
        if (s > best) best = s;
      }
      if (best > 0) matched++;
      score += best;
    }
    final needed = q.length <= 2 ? q.length : (q.length * 0.6).ceil();
    return matched >= needed ? score : 0;
  }

  /// يطابق كل كلمة في الاستعلام مع أي جزء من النص.
  static bool matches(String normalizedText, String query) {
    final q = normalize(query);
    if (q.isEmpty) return true;
    for (final token in q.split(' ')) {
      if (!normalizedText.contains(token)) return false;
    }
    return true;
  }

  static const gradeNames = {1: 'الصف الأول', 2: 'الصف الثاني', 3: 'الصف الثالث'};
  static const gradeShort = {1: 'أولى', 2: 'ثانية', 3: 'ثالثة'};

  static String grade(int g) => gradeNames[g] ?? 'الصف $g';

  /// يحاول يفهم الصف من نص الإكسيل: "1" أو "الأول" أو "أولى" أو "الصف الثاني"...
  static int? parseGrade(String raw) {
    final s = normalize(raw);
    if (s.isEmpty) return null;
    final digit = RegExp(r'\d+').firstMatch(s);
    if (digit != null) {
      final v = int.tryParse(digit.group(0)!);
      if (v != null && v >= 1 && v <= 6) return v;
    }
    if (s.contains('اول') || s.contains('اولي') || s.contains('اولى')) return 1;
    if (s.contains('ثاني') || s.contains('تاني')) return 2;
    if (s.contains('ثالث') || s.contains('تالت')) return 3;
    return null;
  }

  /// تنظيف اسم التخصص: يوحد المسافات ويحول الأرقام العربية لأرقام عادية.
  static String cleanSpec(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final b = StringBuffer();
    for (final r in s.runes) {
      var ch = String.fromCharCode(r);
      final ai = _arabicDigits.indexOf(ch);
      if (ai >= 0) ch = '$ai';
      b.write(ch);
    }
    s = b.toString();
    // "لحام 1" و "لحام1" و "لحام (1)" يبقوا نفس الشكل
    s = s.replaceAllMapped(RegExp(r'\s*[\(\-]?\s*(\d+)\s*\)?\s*$'), (m) => ' ${m[1]}');
    return s.trim();
  }

  static final _money = NumberFormat('#,##0.##', 'en');
  static String money(num v) => '${_money.format(v)} ج';
  static String num0(num v) => _money.format(v);

  static String date(DateTime d) => DateFormat('yyyy/MM/dd', 'en').format(d);
  static String dateShort(DateTime d) => DateFormat('MM/dd', 'en').format(d);
  static String dateTime(DateTime d) => DateFormat('yyyy/MM/dd  hh:mm a', 'en').format(d);
  static String? dateOf(String? iso) =>
      iso == null ? null : date(DateTime.parse(iso));
}
