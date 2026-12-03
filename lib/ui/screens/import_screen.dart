import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../services/excel_import.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'groups_picker_screen.dart';

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});
  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  ParsedSheet? parsed;
  String? fileName;
  bool busy = false;

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx', 'csv']);
    if (files.isEmpty) return;
    setState(() => busy = true);
    try {
      final f = files.first;
      final bytes = await f.readAsBytes();
      final p = ExcelImporter.parse(bytes, f.name);
      setState(() {
        parsed = p;
        fileName = f.name;
      });
      if (p.rows.isEmpty && mounted) {
        toast(context, 'مفيش طلاب اتقرأوا من الملف، اتأكد من الأعمدة', type: ToastType.error);
      }
    } catch (e) {
      if (mounted) {
        toast(context, 'تعذر قراءة الملف. احفظه بصيغة xlsx وجرب تاني', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _import() async {
    final st = context.read<AppState>();
    setState(() => busy = true);
    final r = await st.db.importStudents(parsed!.rows);
    // لو أول استيراد ومفيش مجموعات مختارة، نختار الكل كبداية
    await st.reload();
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, 'تم إضافة ${r.added} طالب${r.updated > 0 ? ' وتحديث ${r.updated}' : ''}');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const GroupsPickerScreen()));
  }

  Future<void> _template() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/نموذج_الطلاب.xlsx');
    await f.writeAsBytes(ExcelImporter.template());
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'نموذج ملف الطلاب - مذكراتي'));
  }

  @override
  Widget build(BuildContext context) {
    final p = parsed;
    final grades = p == null ? <int>[] : (p.groups.keys.map((k) => GroupRef.fromKey(k).grade).toSet().toList()..sort());
    return Scaffold(
      appBar: AppBar(title: const Text('استيراد الطلاب من إكسيل')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.table_chart_rounded, color: AppColors.green),
                SizedBox(width: 8),
                Text('شكل الملف المطلوب', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
              const SizedBox(height: 10),
              Table(
                border: TableBorder.all(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(8)),
                children: [
                  TableRow(
                      decoration: BoxDecoration(color: AppColors.navy.withValues(alpha: 0.08)),
                      children: ['مسلسل', 'اسم الطالب', 'التخصص', 'الصف الدراسي']
                          .map((h) => Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(h,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))))
                          .toList()),
                  TableRow(
                      children: ['1', 'محمد أحمد', 'ديزل', 'الأول']
                          .map((h) => Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(h, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))))
                          .toList()),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                  '• التطبيق بيقسم الطلاب تلقائياً لمجموعات حسب الصف والتخصص.\n'
                  '• الصف ممكن يتكتب 1 أو الأول أو أولى.\n'
                  '• لو استوردت الملف تاني، الطلاب الموجودين مش هيتكرروا.\n'
                  '• لو كل صف في شيت لوحده واسم الشيت فيه الصف، هيتفهم برضه.',
                  style: TextStyle(height: 1.7)),
              const SizedBox(height: 8),
              TextButton.icon(
                  onPressed: _template, icon: const Icon(Icons.download_rounded), label: const Text('تحميل نموذج فاضي')),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: busy ? null : _pick,
          icon: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.upload_file_rounded),
          label: Text(p == null ? 'اختيار ملف الإكسيل' : 'اختيار ملف آخر'),
        ),
        if (p != null) ...[
          SectionTitle('معاينة: $fileName'),
          Row(children: [
            _stat('${p.rows.length}', 'طالب', AppColors.navy),
            _stat('${p.groups.length}', 'مجموعة', AppColors.purple),
            _stat('${p.errors.length}', 'صف به خطأ', p.errors.isEmpty ? AppColors.green : AppColors.red),
          ]),
          for (final g in grades) ...[
            SectionTitle(Ar.grade(g)),
            Card(
              child: Column(children: [
                for (final e in p.groups.entries.where((e) => GroupRef.fromKey(e.key).grade == g))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.groups_2_rounded),
                    title: Text(GroupRef.fromKey(e.key).spec, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Pill('${e.value} طالب', AppColors.navy),
                  ),
              ]),
            ),
          ],
          if (p.errors.isNotEmpty) ...[
            const SectionTitle('صفوف لم تُقرأ'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(p.errors.take(30).join('\n'), style: const TextStyle(color: AppColors.red, height: 1.6)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.green),
            onPressed: busy || p.rows.isEmpty ? null : _import,
            icon: const Icon(Icons.check_circle_rounded),
            label: Text('استيراد ${p.rows.length} طالب'),
          ),
        ],
      ]),
    );
  }

  Widget _stat(String v, String l, Color c) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(v, style: TextStyle(color: c, fontSize: 20, fontWeight: FontWeight.w800)),
            Text(l),
          ]),
        ),
      );
}
