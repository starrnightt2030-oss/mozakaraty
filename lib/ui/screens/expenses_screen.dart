import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('المصروفات والأرباح'),
        actions: [
          IconButton(
            tooltip: st.balancesVisible ? 'إخفاء الأرصدة' : 'إظهار الأرصدة',
            onPressed: () async {
              if (st.balancesVisible) {
                st.setBalancesVisible(false);
              } else if (await requireAuth(context, reason: 'إظهار الأرصدة')) {
                st.setBalancesVisible(true);
              }
            },
            icon: Icon(st.balancesVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showExpenseEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('مصروف جديد'),
      ),
      body: FutureBuilder<List<Expense>>(
        key: ValueKey(st.version),
        future: st.db.expenses(st.termId!),
        builder: (c, snap) {
          final list = snap.data ?? [];
          final byGrade = <int?, double>{};
          for (final e in list) {
            byGrade[e.grade] = (byGrade[e.grade] ?? 0) + e.amount;
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(24)),
              child: Column(children: [
                Row(children: [
                  _big('المحصّل', st.totalPaid, const Color(0xFF9CF0C2)),
                  _big('المصروفات', st.expensesTotal, const Color(0xFFFFD98A)),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  _big('صافي الربح', st.profit, Colors.white),
                  _big('ليك عند الطلاب', st.totalRemaining, const Color(0xFFFFB4A8)),
                ]),
              ]),
            ),
            if (byGrade.isNotEmpty) ...[
              const SectionTitle('حسب الصف'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in byGrade.entries)
                  Chip(
                    avatar: const Icon(Icons.pie_chart_rounded, size: 18),
                    label: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${e.key == null ? 'عام' : Ar.gradeShort[e.key]}: '),
                      Money(e.value, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ]),
            ],
            SectionTitle('سجل المصروفات (${list.length})'),
            if (list.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('سجّل تكاليف التصوير والتجليد هنا عشان تعرف صافي ربحك',
                      textAlign: TextAlign.center),
                ),
              )
            else
              Card(
                child: Column(children: [
                  for (final e in list)
                    ListTile(
                      leading: const CircleAvatar(
                          backgroundColor: Color(0x22EF8A17), child: Icon(Icons.print_rounded, color: AppColors.orange)),
                      title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text([
                        Ar.date(e.date),
                        e.grade == null ? 'عام' : Ar.grade(e.grade!),
                        if (e.note.isNotEmpty) e.note
                      ].join(' • ')),
                      trailing: Money(e.amount,
                          style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.orange)),
                      onTap: () => showExpenseEditor(context, expense: e),
                    ),
                ]),
              ),
          ]);
        },
      ),
    );
  }

  Widget _big(String l, double v, Color c) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5)),
          FittedBox(child: Money(v, style: TextStyle(color: c, fontSize: 22, fontWeight: FontWeight.w800))),
        ]),
      );
}

Future<void> showExpenseEditor(BuildContext context, {Expense? expense}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExpenseEditor(expense: expense),
    );

class _ExpenseEditor extends StatefulWidget {
  final Expense? expense;
  const _ExpenseEditor({this.expense});
  @override
  State<_ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<_ExpenseEditor> {
  late final title = TextEditingController(text: widget.expense?.title ?? '');
  late final amount =
      TextEditingController(text: widget.expense == null ? '' : Ar.num0(widget.expense!.amount).replaceAll(',', ''));
  late final note = TextEditingController(text: widget.expense?.note ?? '');
  late DateTime date = widget.expense?.date ?? DateTime.now();
  late int? grade = widget.expense?.grade;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.expense == null ? 'مصروف جديد' : 'تعديل المصروف',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'البند')),
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [
              for (final t in ['تصوير مذكرات', 'تجليد', 'ورق وحبر', 'مواصلات'])
                ActionChip(label: Text(t), onPressed: () => title.text = t),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: NumberField(controller: amount, label: 'المبلغ', suffix: 'ج')),
              const SizedBox(width: 8),
              Expanded(child: DateTile(date: date, onChanged: (d) => setState(() => date = d))),
            ]),
            const SizedBox(height: 10),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('عام')),
                ButtonSegment(value: 1, label: Text('الأول')),
                ButtonSegment(value: 2, label: Text('الثاني')),
                ButtonSegment(value: 3, label: Text('الثالث')),
              ],
              selected: {grade ?? 0},
              onSelectionChanged: (v) => setState(() => grade = v.first == 0 ? null : v.first),
            ),
            const SizedBox(height: 10),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
            const SizedBox(height: 16),
            Row(children: [
              if (widget.expense != null)
                IconButton.filledTonal(
                  style: IconButton.styleFrom(foregroundColor: AppColors.red),
                  onPressed: () async {
                    if (!await confirm(context, 'حذف المصروف؟', widget.expense!.title, ok: 'حذف', danger: true)) {
                      return;
                    }
                    await st.db.deleteExpense(widget.expense!.id);
                    await st.reload();
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_rounded),
                ),
              if (widget.expense != null) const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final v = parseNum(amount.text);
                    if (title.text.trim().isEmpty || v <= 0) {
                      toast(context, 'اكتب البند والمبلغ', type: ToastType.error);
                      return;
                    }
                    await st.db.saveExpense(
                        id: widget.expense?.id,
                        termId: st.termId!,
                        title: title.text,
                        amount: v,
                        date: date,
                        grade: grade,
                        note: note.text.trim());
                    await st.reload();
                    if (context.mounted) {
                      Navigator.pop(context);
                      toast(context, 'تم حفظ المصروف');
                    }
                  },
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
