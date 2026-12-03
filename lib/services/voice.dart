import 'package:flutter/services.dart';

/// البحث بالصوت عن طريق شاشة جوجل الصوتية في أندرويد.
class Voice {
  static const _ch = MethodChannel('mozakaraty/voice');

  /// يرجع الاحتمالات اللي اتسمعت (أفضلها الأول)، أو null لو الخدمة مش موجودة.
  static Future<List<String>?> listen({String prompt = 'قول اسم الطالب'}) async {
    try {
      final r = await _ch.invokeMethod<List<dynamic>>('listen', {'prompt': prompt});
      return (r ?? const []).map((e) => '$e').where((e) => e.trim().isNotEmpty).toList();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
