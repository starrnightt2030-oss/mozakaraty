import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class SubjectsScreen extends StatelessWidget {
  final int initialTab;
  const SubjectsScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text('المواد والمخزون • ${st.term?.name ?? ''}'),
          bottom: const TabBar(
            labelStyle: TextStyle(fontFamily: AppTheme.font, fontWeight: FontWeight.w800),
            tabs: [Tab(text: 'المواد والأسعار'), Tab(text: 'مخزون المذكرات')],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showSubjectEditor(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('مادة جديدة'),
        ),
        body: const TabBarView(children: [_SubjectsTab(), _StockTab()]),
      ),
    );
  }
}

class _SubjectsTab extends StatelessWidget {
  const _SubjectsTab();
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final subs = st.subjects;
    if (subs.isEmpty) {
      return EmptyState(
        icon: Icons.menu_book_rounded,
        title: 'مفيش مواد في الترم ده',
        subtitle: 'أضف المواد اللي بتدرّسها وسعر كل مذكرة',
        action: FilledButton(onPressed: () => showSubjectEditor(context), child: const Text('إضافة مادة')),
      );
    }
    final grades = subs.map((s) => s.grade).toSet().toList()..sort();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
      for (final g in grades) ...[
        SectionTitle(Ar.grade(g)),
        Card(
          child: Column(children: [
            for (final s in subs.where((s) => s.grade == g))
              ListTile(
                leading: const CircleAvatar(
                    backgroundColor: Color(0x1A0B3A8C), child: Icon(Icons.menu_book_rounded, color: AppColors.navy)),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(s.specs.isEmpty ? 'كل التخصصات' : s.specs.join('، '),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: Text(Ar.money(s.price),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)),
                onTap: () => showSubjectEditor(context, subject: s),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _StockTab extends StatelessWidget {
  const _StockTab();
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    if (st.stock.isEmpty) {
      return const EmptyState(icon: Icons.inventory_2_rounded, title: 'أضف المواد الأول');
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: st.stock.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (c, i) {
        final s = st.stock[i];
        final ratio = s.printed == 0 ? 0.0 : (s.delivered / s.printed).clamp(0.0, 1.0);
        final color = s.printed == 0
            ? Colors.grey
            : s.inStock <= 0
                ? AppColors.red
                : s.low
                    ? AppColors.orange
                    : AppColors.green;
        Widget n(String v, String l) => Expanded(
              child: Column(children: [
                Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                Text(l, style: const TextStyle(fontSize: 11.5)),
              ]),
            );
        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => showStockSheet(context, s),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.subject.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(s.subject.scopeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ]),
                  ),
                  Pill(s.printed == 0 ? 'لم يُسجل' : 'في المخزن ${s.inStock}', color),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  n('${s.printed}', 'اتصور'),
                  n('${s.booked}', 'محجوز'),
                  n('${s.delivered}', 'اتسلم'),
                  n('${s.booked - s.delivered}', 'منتظر تسليم'),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                      value: ratio, minHeight: 8, color: color, backgroundColor: color.withValues(alpha: 0.12)),
                ),
                if (s.printed < s.booked)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('محتاج تصوّر ${s.booked - s.printed} نسخة كمان للحجوزات الحالية',
                        style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

Future<void> showStockSheet(BuildContext context, SubjectStock s) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StockSheet(s: s),
    );

class _StockSheet extends StatefulWidget {
  final SubjectStock s;
  const _StockSheet({required this.s});
  @override
  State<_StockSheet> createState() => _StockSheetState();
}

class _StockSheetState extends State<_StockSheet> {
  final qty = TextEditingController();
  final note = TextEditingController();
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('مخزون ${widget.s.subject.name}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          Text('اتصور ${widget.s.printed} • اتسلم ${widget.s.delivered} • في المخزن ${widget.s.inStock}'),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: NumberField(controller: qty, label: 'عدد النسخ المصورة', decimal: false, autofocus: true)),
            const SizedBox(width: 8),
            Expanded(child: DateTile(date: date, onChanged: (d) => setState(() => date = d))),
          ]),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (مثلاً: دفعة تانية)')),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () async {
              final n = parseNum(qty.text).toInt();
              if (n == 0) return;
              await st.db.addStock(widget.s.subject.id, n, date, note.text.trim());
              await st.reload();
              if (context.mounted) {
                Navigator.pop(context);
                toast(context, 'تم إضافة $n نسخة للمخزون');
              }
            },
            icon: const Icon(Icons.add_box_rounded),
            label: const Text('إضافة للمخزون'),
          ),
          FutureBuilder<List<StockEntry>>(
            future: st.db.stockEntries(widget.s.subject.id),
            builder: (c, snap) {
              final l = snap.data ?? [];
              if (l.isEmpty) return const SizedBox.shrink();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SectionTitle('دفعات التصوير'),
                for (final e in l)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.print_rounded),
                    title: Text('${e.qty} نسخة', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([Ar.date(e.date), if (e.note.isNotEmpty) e.note].join(' • ')),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        await st.db.deleteStock(e.id);
                        await st.reload();
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

Future<void> showSubjectEditor(BuildContext context, {Subject? subject}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SubjectEditor(subject: subject),
    );

class _SubjectEditor extends StatefulWidget {
  final Subject? subject;
  const _SubjectEditor({this.subject});
  @override
  State<_SubjectEditor> createState() => _SubjectEditorState();
}

class _SubjectEditorState extends State<_SubjectEditor> {
  late final name = TextEditingController(text: widget.subject?.name ?? '');
  late final price =
      TextEditingController(text: widget.subject == null ? '' : Ar.num0(widget.subject!.price).replaceAll(',', ''));
  late int grade = widget.subject?.grade ?? 1;
  late Set<String> specs = {...?widget.subject?.specs};
  late bool allSpecs = widget.subject?.specs.isEmpty ?? false;

  @override
  void initState() {
    super.initState();
    if (widget.subject == null) {
      final st = context.read<AppState>();
      final mine = st.myGroups;
      if (mine.isNotEmpty) grade = mine.first.grade;
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    // التخصصات المتاحة للصف: المختارة أولاً ثم الباقي
    final gradeGroups = st.allGroups.where((g) => g.grade == grade).toList()
      ..sort((a, b) => (st.enabledGroups.contains(b.key) ? 1 : 0) - (st.enabledGroups.contains(a.key) ? 1 : 0));
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.subject == null ? 'مادة جديدة' : 'تعديل المادة',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'اسم المادة / المذكرة', prefixIcon: Icon(Icons.menu_book_rounded))),
            const SizedBox(height: 10),
            NumberField(controller: price, label: 'سعر المذكرة', suffix: 'ج'),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('الأول')),
                ButtonSegment(value: 2, label: Text('الثاني')),
                ButtonSegment(value: 3, label: Text('الثالث')),
              ],
              selected: {grade},
              onSelectionChanged: (v) => setState(() {
                grade = v.first;
                specs.clear();
              }),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: allSpecs,
              onChanged: (v) => setState(() => allSpecs = v),
              title: const Text('لكل تخصصات الصف', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (!allSpecs)
              gradeGroups.isEmpty
                  ? const Text('مفيش تخصصات مستوردة للصف ده', style: TextStyle(color: AppColors.orange))
                  : Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final g in gradeGroups)
                        FilterChip(
                          label: Text(g.spec),
                          selected: specs.contains(g.spec),
                          onSelected: (v) => setState(() => v ? specs.add(g.spec) : specs.remove(g.spec)),
                        ),
                    ]),
            const SizedBox(height: 16),
            Row(children: [
              if (widget.subject != null)
                IconButton.filledTonal(
                  style: IconButton.styleFrom(foregroundColor: AppColors.red),
                  onPressed: () async {
                    final used = await st.db.subjectUsage(widget.subject!.id);
                    if (!context.mounted) return;
                    final ok = await confirm(
                        context,
                        'حذف المادة؟',
                        used > 0
                            ? 'المادة دي محجوزة لـ $used طالب. الحذف هيلغي حجوزاتهم ويغير حساباتهم.'
                            : 'هيتم حذف ${widget.subject!.name}',
                        ok: 'حذف',
                        danger: true);
                    if (!ok) return;
                    await st.db.deleteSubject(widget.subject!.id);
                    await st.reload();
                    if (context.mounted) {
                      Navigator.pop(context);
                      toast(context, 'تم حذف المادة', type: ToastType.info);
                    }
                  },
                  icon: const Icon(Icons.delete_rounded),
                ),
              if (widget.subject != null) const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    if (name.text.trim().isEmpty) {
                      toast(context, 'اكتب اسم المادة', type: ToastType.error);
                      return;
                    }
                    if (!allSpecs && specs.isEmpty) {
                      toast(context, 'اختار تخصص واحد على الأقل أو "لكل تخصصات الصف"', type: ToastType.error);
                      return;
                    }
                    final newPrice = parseNum(price.text);
                    var applyOld = false;
                    if (widget.subject != null && newPrice != widget.subject!.price) {
                      final used = await st.db.subjectUsage(widget.subject!.id);
                      if (used > 0 && context.mounted) {
                        applyOld = await confirm(context, 'تغيير السعر',
                            'المادة محجوزة لـ $used طالب. تطبّق السعر الجديد على حجوزاتهم كمان؟',
                            ok: 'طبّق على الكل');
                      }
                    }
                    await st.db.saveSubject(
                      id: widget.subject?.id,
                      termId: st.termId!,
                      grade: grade,
                      specs: allSpecs ? [] : specs.toList(),
                      name: name.text,
                      price: newPrice,
                    );
                    if (applyOld) await st.db.repriceEnrollments(widget.subject!.id, newPrice);
                    await st.reload();
                    if (context.mounted) {
                      Navigator.pop(context);
                      toast(context, 'تم حفظ المادة');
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
