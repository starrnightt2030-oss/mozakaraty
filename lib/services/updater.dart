import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/theme.dart';
import '../data/db.dart';

class UpdateInfo {
  final String version;
  final int build;
  final String url;
  final String notes;
  UpdateInfo(this.version, this.build, this.url, this.notes);
}

/// التحديث التلقائي: يقرأ آخر إصدار من مستودع الإصدارات على GitHub،
/// ولو رقمه أكبر من النسخة المتثبتة ينزّل الـ APK ويفتح شاشة التثبيت.
class Updater {
  static const repo = String.fromEnvironment('UPDATE_REPO', defaultValue: 'starrnightt2030-oss/mozakaraty');

  static Future<String> currentVersion() async {
    try {
      final p = await PackageInfo.fromPlatform();
      return '${p.version} (${p.buildNumber})';
    } catch (_) {
      return '—';
    }
  }

  static Future<UpdateInfo?> check() async {
    if (!Platform.isAndroid) return null;
    final info = await PackageInfo.fromPlatform();
    final current = int.tryParse(info.buildNumber) ?? 0;
    final res = await http
        .get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
            headers: {'Accept': 'application/vnd.github+json'})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final tag = (j['tag_name'] as String? ?? '').replaceFirst('v', '');
    final build = int.tryParse(tag.split('+').last) ?? 0;
    if (build <= current) return null;
    final assets = (j['assets'] as List? ?? []).cast<Map<String, dynamic>>();
    final apk = assets.where((a) => (a['name'] as String).endsWith('.apk')).firstOrNull;
    if (apk == null) return null;
    return UpdateInfo(tag.split('+').first, build, apk['browser_download_url'] as String, (j['body'] as String?) ?? '');
  }

  /// فحص تلقائي مرة كل 12 ساعة عند فتح التطبيق.
  static Future<void> autoCheck(BuildContext context) async {
    try {
      final last = int.tryParse(await AppDb.instance.getSetting('update_checked_at') ?? '') ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < const Duration(hours: 12).inMilliseconds) return;
      await AppDb.instance.setSetting('update_checked_at', '$now');
      final u = await check();
      if (u != null && context.mounted) await prompt(context, u);
    } catch (_) {}
  }

  static Future<void> prompt(BuildContext context, UpdateInfo u) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(Icons.system_update_rounded, color: AppColors.green, size: 40),
        title: Text('تحديث جديد ${u.version}'),
        content: SingleChildScrollView(
          child: Text(u.notes.trim().isEmpty ? 'في نسخة أحدث من مذكراتي. بياناتك هتفضل زي ما هي.' : u.notes),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('بعدين')),
          FilledButton.icon(
            onPressed: () => Navigator.pop(d, true),
            icon: const Icon(Icons.download_rounded),
            label: const Text('تحديث الآن'),
          ),
        ],
      ),
    );
    if (go == true && context.mounted) await install(context, u);
  }

  static Future<void> install(BuildContext context, UpdateInfo u) async {
    final progress = ValueNotifier<String>('جاري التحميل...');
    final percent = ValueNotifier<double?>(null);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: const Text('تحديث مذكراتي'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ValueListenableBuilder<double?>(
            valueListenable: percent,
            builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8)),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String>(valueListenable: progress, builder: (_, v, _) => Text(v)),
        ]),
      ),
    );
    try {
      OtaUpdate().execute(u.url, destinationFilename: 'mozakaraty.apk').listen((e) {
        switch (e.status) {
          case OtaStatus.DOWNLOADING:
            final p = double.tryParse(e.value ?? '');
            percent.value = p == null ? null : p / 100;
            progress.value = 'جاري التحميل ${e.value ?? ''}%';
          case OtaStatus.INSTALLING:
          case OtaStatus.INSTALLATION_DONE:
            if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
          default:
            progress.value = 'حصلت مشكلة في التحديث، حاول تاني بعد شوية';
            Future.delayed(const Duration(seconds: 2), () {
              if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
            });
        }
      });
    } catch (_) {
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }
}
