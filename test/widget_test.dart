import 'package:flutter_test/flutter_test.dart';
import 'package:mozakaraty/core/arabic.dart';

void main() {
  test('normalize Arabic', () {
    expect(Ar.normalize('أحمد  إبراهيم'), 'احمد ابراهيم');
    expect(Ar.parseGrade('الصف الأول'), 1);
    expect(Ar.parseGrade('ثانية'), 2);
    expect(Ar.parseGrade('٣'), 3);
    expect(Ar.cleanSpec('لحام وقطع بالغاز ١'), 'لحام وقطع بالغاز 1');
    expect(Ar.cleanSpec('تركيبات كهربية(2)'), 'تركيبات كهربية 2');
    expect(Ar.matches(Ar.normalize('محمد أحمد علي'), 'احمد علي'), true);
  });

  test('voice fuzzy search', () {
    final n = Ar.normalize('عبدالرحمن محمد السيد عبدالله');
    expect(Ar.fuzzyScore(n, 'عبد الرحمن محمد') > 0, true);
    expect(Ar.fuzzyScore(n, 'عبد الرحمان محمد السيد') > 0, true); // نطق مختلف
    expect(Ar.fuzzyScore(n, 'عبدالرحمن') > 0, true);
    expect(Ar.fuzzyScore(n, 'كريم حسن') == 0, true);
    final a = Ar.normalize('ابراهيم احمد ابراهيم احمد');
    expect(Ar.fuzzyScore(a, 'إبراهيم أحمد.') > 0, true);
    expect(Ar.fuzzyScore(a, 'ابراهيم احمد') > Ar.fuzzyScore(Ar.normalize('احمد ابراهيم'), 'ابراهيم احمد'), true);
  });
}
