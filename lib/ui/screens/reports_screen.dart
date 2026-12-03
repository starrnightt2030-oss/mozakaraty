import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../services/pdf_reports.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final groups = st.myGroups;
    final grades = groups.map((g) => g.grade).toSet().toList()..sort();

    Widget item(IconData icon, Color color, String title, String sub, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: color),
              ),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(sub),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: onTap,
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('التقارير')),
      body: groups.isEmpty
          ? const EmptyState(icon: Icons.picture_as_pdf_rounded, title: 'اختار مجموعاتك الأول عشان تطلع تقارير')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              const SectionTitle('تقارير تفصيلية'),
              item(Icons.groups_rounded, AppColors.navy, 'تقرير مجموعة', 'كل طالب: المواد، استلم امتى، دفع كام وامتى',
                  () async {
                final g = await _pickGroup(context, groups);
                if (g != null && context.mounted) _open(context, ReportRequest(ReportKind.group, group: g));
              }),
              item(Icons.school_rounded, AppColors.purple, 'تقرير صف دراسي', 'ملخص + تفاصيل كل تخصصات الصف', () async {
                final g = await _pickGrade(context, grades);
                if (g != null && context.mounted) _open(context, ReportRequest(ReportKind.grade, grade: g));
              }),
              item(Icons.summarize_rounded, AppColors.green, 'التقرير الشامل', 'كل شغلك: المالية وملخص كل المجموعات بالتفاصيل',
                  () async {
                final details = await confirm(context, 'التقرير الشامل', 'تحب تضيف تفاصيل كل طالب في كل مجموعة؟',
                    ok: 'مع التفاصيل');
                if (context.mounted) _open(context, ReportRequest(ReportKind.all, withDetails: details));
              }),
              const SectionTitle('تقارير المتابعة'),
              item(Icons.money_off_rounded, AppColors.red, 'المتأخرين في الدفع', 'كل طالب عليه فلوس والباقي عليه',
                  () => _open(context, const ReportRequest(ReportKind.debtors))),
              item(Icons.receipt_long_rounded, AppColors.blue, 'سجل الدفعات', 'كل دفعة بتاريخها ومبلغها', () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                  helpText: 'اختار الفترة (أو إلغاء لكل الفترات)',
                );
                if (context.mounted) {
                  _open(context, ReportRequest(ReportKind.payments, from: range?.start, to: range?.end));
                }
              }),
              item(Icons.inventory_2_rounded, AppColors.orange, 'المخزون والمصروفات', 'اتصور كام، اتسلم كام، صرفت كام',
                  () => _open(context, const ReportRequest(ReportKind.stockExpenses))),
            ]),
    );
  }

  void _open(BuildContext context, ReportRequest r) {
    final st = context.read<AppState>();
    final gen = PdfReports(
      db: st.db,
      termId: st.termId!,
      termName: st.term?.name ?? '',
      teacher: st.teacherName,
      enabled: st.enabledGroups,
    );
    final name = 'مذكراتي_${PdfReports.title(r).replaceAll(RegExp(r'[^؀-ۿ\w]+'), '_')}_${Ar.date(DateTime.now()).replaceAll('/', '-')}.pdf';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(PdfReports.title(r), style: const TextStyle(fontSize: 16))),
          body: PdfPreview(
            build: (_) => gen.build(r),
            pdfFileName: name,
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
            loadingWidget: const Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }

  Future<GroupRef?> _pickGroup(BuildContext context, List<GroupRef> groups) => showModalBottomSheet<GroupRef>(
        context: context,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('اختار المجموعة', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            ),
            for (final g in groups)
              ListTile(
                leading: const Icon(Icons.groups_rounded),
                title: Text(g.spec, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(Ar.grade(g.grade)),
                onTap: () => Navigator.pop(c, g),
              ),
          ]),
        ),
      );

  Future<int?> _pickGrade(BuildContext context, List<int> grades) => showModalBottomSheet<int>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final g in grades)
              ListTile(
                leading: const Icon(Icons.school_rounded),
                title: Text(Ar.grade(g), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(c, g),
              ),
          ]),
        ),
      );
}
