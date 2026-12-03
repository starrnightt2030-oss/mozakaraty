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
}
