import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../services/updater.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'expenses_screen.dart';
import 'groups_picker_screen.dart';
import 'import_screen.dart';
import 'subjects_screen.dart';
import 'terms_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    Widget tile(IconData icon, Color color, String title,
            {String? subtitle, Widget? trailing, VoidCallback? onTap, Color? titleColor}) =>
        ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: titleColor)),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_left_rounded) : null),
          onTap: onTap,
        );

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        const SectionTitle('الحساب'),
        Card(
          child: Column(children: [
            tile(Icons.person_rounded, AppColors.navy, 'اسم المدرس',
                subtitle: st.teacherName.isEmpty ? 'بيظهر في التقارير' : st.teacherName, onTap: () async {
              final c = TextEditingController(text: st.teacherName);
              final v = await showDialog<String>(
                context: context,
                builder: (d) => AlertDialog(
                  title: const Text('اسم المدرس'),
                  content: TextField(controller: c, autofocus: true),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('حفظ')),
                  ],
                ),
              );
              if (v != null) await st.setTeacherName(v);
            }),
            tile(Icons.date_range_rounded, AppColors.purple, 'الترمات',
                subtitle: 'الحالي: ${st.term?.name ?? ''}', onTap: () => push(const TermsScreen())),
          ]),
        ),
        const SectionTitle('البيانات'),
        Card(
          child: Column(children: [
            tile(Icons.upload_file_rounded, AppColors.green, 'استيراد الطلاب من إكسيل',
                subtitle: '${st.groupCounts.values.fold(0, (a, b) => a + b)} طالب في ${st.allGroups.length} مجموعة',
                onTap: () => push(const ImportScreen())),
            tile(Icons.groups_rounded, AppColors.navy, 'مجموعاتي (التخصصات اللي بدرّس لها)',
                subtitle: '${st.enabledGroups.length} مجموعة مختارة', onTap: () => push(const GroupsPickerScreen())),
            tile(Icons.menu_book_rounded, AppColors.blue, 'المواد والأسعار والمخزون',
                subtitle: '${st.subjects.length} مادة في الترم الحالي', onTap: () => push(const SubjectsScreen())),
            tile(Icons.receipt_long_rounded, AppColors.orange, 'المصروفات والأرباح',
                onTap: () => push(const ExpensesScreen())),
          ]),
        ),
        const SectionTitle('الأمان'),
        Card(
          child: Column(children: [
            tile(Icons.password_rounded, AppColors.navy, 'تغيير الرمز السري', onTap: () => _changePin(context)),
            tile(Icons.fingerprint_rounded, AppColors.green, 'الدخول بالبصمة',
                subtitle: st.biometricAvailable ? 'لفتح التطبيق وإظهار الأرصدة' : 'الجهاز ده مفيهوش بصمة مفعّلة',
                trailing: Switch(
                  value: st.biometricEnabled && st.biometricAvailable,
                  onChanged: !st.biometricAvailable
                      ? null
                      : (v) async {
                          if (await requireAuth(context, reason: 'تأكيد')) await st.setBiometric(v);
                        },
                )),
            tile(Icons.lock_rounded, AppColors.purple, 'قفل التطبيق الآن', onTap: st.lock),
          ]),
        ),
        const SectionTitle('المظهر والأصوات'),
        Card(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('تلقائي')),
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('فاتح')),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('ليلي')),
                ],
                selected: {st.themeMode},
                onSelectionChanged: (v) => st.setTheme(v.first),
              ),
            ),
            tile(Icons.volume_up_rounded, AppColors.gold, 'أصوات التنبيهات',
                trailing: Switch(value: st.soundsEnabled, onChanged: st.setSounds)),
          ]),
        ),
        const SectionTitle('النسخ الاحتياطي'),
        Card(
          child: Column(children: [
            tile(Icons.cloud_upload_rounded, AppColors.blue, 'إنشاء نسخة احتياطية',
                subtitle: 'احفظها على Google Drive أو ابعتها لنفسك', onTap: () => _backup(context)),
            tile(Icons.settings_backup_restore_rounded, AppColors.green, 'استرجاع نسخة احتياطية',
                subtitle: 'هيستبدل كل البيانات الحالية', onTap: () => _restore(context)),
          ]),
        ),
        const SectionTitle('التحديثات'),
        Card(
          child: FutureBuilder<String>(
            future: Updater.currentVersion(),
            builder: (c, v) => tile(Icons.system_update_rounded, AppColors.green, 'التحقق من وجود تحديث',
                subtitle: 'النسخة الحالية: ${v.data ?? '...'}', onTap: () async {
              toast(context, 'جاري البحث عن تحديث...', type: ToastType.info);
              try {
                final u = await Updater.check();
                if (!context.mounted) return;
                if (u == null) {
                  toast(context, 'عندك آخر نسخة 👍');
                } else {
                  await Updater.prompt(context, u);
                }
              } catch (_) {
                if (context.mounted) toast(context, 'تأكد من الاتصال بالإنترنت', type: ToastType.error);
              }
            }),
          ),
        ),
        const SectionTitle('منطقة الخطر'),
        Card(
          child: tile(Icons.delete_forever_rounded, AppColors.red, 'إعادة ضبط التطبيق بالكامل',
              titleColor: AppColors.red,
              subtitle: 'مسح كل الطلاب والحسابات والإعدادات',
              onTap: () => _reset(context)),
        ),
        const SizedBox(height: 24),
        Center(
          child: Column(children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/images/logo_512.png', width: 56, height: 56)),
            const SizedBox(height: 6),
            const Text('مذكراتي', style: TextStyle(fontWeight: FontWeight.w700)),
            Text('إدارة المذكرات المدرسية', style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _changePin(BuildContext context) async {
    final st = context.read<AppState>();
    if (!await requireAuth(context, reason: 'أدخل الرمز الحالي')) return;
    if (!context.mounted) return;
    String? first;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: PinPad(
            key: ValueKey(first == null),
            title: first == null ? 'الرمز الجديد' : 'أعد إدخال الرمز الجديد',
            subtitle: '4 أرقام',
            onComplete: (pin) async {
              if (first == null) {
                set(() => first = pin);
                return true;
              }
              if (pin != first) return false;
              await st.setPin(pin);
              if (c.mounted) Navigator.pop(c);
              return true;
            },
          ),
        ),
      ),
    );
    if (first != null && context.mounted) toast(context, 'تم تغيير الرمز السري');
  }

  Future<void> _backup(BuildContext context) async {
    try {
      final src = await AppDb.instance.path();
      final dir = await getTemporaryDirectory();
      final name = 'mozakaraty_backup_${Ar.date(DateTime.now()).replaceAll('/', '-')}.db';
      final out = await File(src).copy('${dir.path}/$name');
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path)], text: 'نسخة احتياطية - مذكراتي'));
    } catch (e) {
      if (context.mounted) toast(context, 'تعذر إنشاء النسخة', type: ToastType.error);
    }
  }

  Future<void> _restore(BuildContext context) async {
    final st = context.read<AppState>();
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || !context.mounted) return;
    final dir = await getTemporaryDirectory();
    final tmp = File('${dir.path}/restore_check.db');
    await tmp.writeAsBytes(await files.first.readAsBytes());
    if (!await AppDb.isValidBackup(tmp.path)) {
      if (context.mounted) toast(context, 'الملف ده مش نسخة احتياطية من مذكراتي', type: ToastType.error);
      return;
    }
    if (!context.mounted) return;
    final ok = await confirm(context, 'استرجاع النسخة؟', 'كل البيانات الحالية هتتستبدل بالنسخة دي.',
        ok: 'استرجاع', danger: true);
    if (!ok || !context.mounted) return;
    if (!await requireAuth(context, reason: 'تأكيد الاسترجاع')) return;
    await st.db.replaceWith(tmp.path);
    await st.afterRestore();
    if (context.mounted) toast(context, 'تم استرجاع النسخة بنجاح');
  }

  Future<void> _reset(BuildContext context) async {
    final st = context.read<AppState>();
    const word = 'تأكيد';
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: AppColors.red, size: 40),
          title: const Text('إعادة ضبط التطبيق'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('هيتم مسح كل الطلاب والمواد والحجوزات والدفعات والمصروفات والإعدادات نهائياً.\n'
                'ننصحك تعمل نسخة احتياطية الأول.'),
            const SizedBox(height: 12),
            const Text('اكتب كلمة "$word" للمتابعة', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            TextField(controller: c, onChanged: (_) => set(() {})),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              onPressed: c.text.trim() == word ? () => Navigator.pop(d, true) : null,
              child: const Text('متابعة'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    // الرمز السري مطلوب دايماً هنا (مش البصمة)
    final pinOk = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: PinPad(
          title: 'أدخل الرمز السري لإعادة الضبط',
          subtitle: 'الخطوة الأخيرة',
          onComplete: (pin) async {
            final good = await st.checkPin(pin);
            if (good && c.mounted) Navigator.pop(c, true);
            return good;
          },
        ),
      ),
    );
    if (pinOk != true) return;
    await st.resetAll();
  }
}
