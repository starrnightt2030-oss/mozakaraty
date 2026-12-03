import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/student_tile.dart';
import 'student_screen.dart';

enum GFilter { all, debt, notReceived, notBooked, done }

class GroupDetailScreen extends StatefulWidget {
  final GroupRef group;
  const GroupDetailScreen({super.key, required this.group});
  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  bool selecting = false;
  final selected = <int>{};
  GFilter filter = GFilter.all;
  String q = '';

  List<StudentSummary> _filtered(List<StudentSummary> all) => all.where((s) {
        if (!Ar.matches(s.student.norm, q)) return false;
        return switch (filter) {
          GFilter.all => true,
          GFilter.debt => s.remaining > 0.001,
          GFilter.notReceived => s.hasBooking && s.received < s.booked,
          GFilter.notBooked => !s.hasBooking,
          GFilter.done => s.payState == PayState.paid && s.deliverState == DeliverState.all,
        };
      }).toList();

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final all = st.groupStudents(widget.group);
    final list = _filtered(all);
    final stats = GroupStats.from(widget.group, all);
    selected.removeWhere((id) => !all.any((s) => s.student.id == id));

    Widget chip(String l, GFilter f, int n) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: ChoiceChip(label: Text('$l ($n)'), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
        );

    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (did, _) {
        if (!did) {
          setState(() {
            selecting = false;
            selected.clear();
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(selecting ? 'تم تحديد ${selected.length}' : widget.group.spec),
            if (!selecting)
              Text(Ar.grade(widget.group.grade),
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
          actions: [
            if (selecting)
              IconButton(
                tooltip: 'تحديد الكل',
                onPressed: () => setState(() {
                  final ids = list.map((e) => e.student.id);
                  if (ids.every(selected.contains)) {
                    selected.removeAll(ids);
                  } else {
                    selected.addAll(ids);
                  }
                }),
                icon: const Icon(Icons.select_all_rounded),
              ),
            IconButton(
              tooltip: selecting ? 'إنهاء التحديد' : 'تحديد مجموعة',
              onPressed: () => setState(() {
                selecting = !selecting;
                selected.clear();
              }),
              icon: Icon(selecting ? Icons.close_rounded : Icons.checklist_rounded),
            ),
            if (!selecting)
              IconButton(
                tooltip: 'إضافة طالب',
                onPressed: () => showStudentEditor(context, group: widget.group),
                icon: const Icon(Icons.person_add_alt_1_rounded),
              ),
          ],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              _mini('${stats.students}', 'طالب', AppColors.navy),
              _mini('${stats.bookedStudents}', 'حجزوا', AppColors.purple),
              _mini('${stats.fullyPaid}', 'سددوا', AppColors.green),
              _mini('${stats.fullyReceived}', 'استلموا', AppColors.blue),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(
                  hintText: 'بحث داخل المجموعة', prefixIcon: Icon(Icons.search_rounded), isDense: true),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              chip('الكل', GFilter.all, all.length),
              chip('عليه فلوس', GFilter.debt, all.where((s) => s.remaining > 0.001).length),
              chip('لم يستلم', GFilter.notReceived, all.where((s) => s.hasBooking && s.received < s.booked).length),
              chip('لم يحجز', GFilter.notBooked, all.where((s) => !s.hasBooking).length),
              chip('خالص ومستلم', GFilter.done,
                  all.where((s) => s.payState == PayState.paid && s.deliverState == DeliverState.all).length),
            ]),
          ),
          if (!selecting && list.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 4),
              child: Row(children: [
                Icon(Icons.touch_app_rounded, size: 15, color: Theme.of(context).colorScheme.outline),
                const SizedBox(width: 4),
                Expanded(
                  child: Text('اضغط مطولاً على طالب لتحديد مجموعة وتسجيل دفع أو استلام جماعي',
                      style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline)),
                ),
              ]),
            ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(icon: Icons.filter_alt_off_rounded, title: 'مفيش طلاب في الفلتر ده')
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (c, i) {
                      final s = list[i];
                      return StudentTile(
                        s,
                        showGroup: false,
                        selected: selecting ? selected.contains(s.student.id) : null,
                        onTap: () {
                          if (selecting) {
                            setState(() => selected.contains(s.student.id)
                                ? selected.remove(s.student.id)
                                : selected.add(s.student.id));
                          } else {
                            Navigator.push(
                                context, MaterialPageRoute(builder: (_) => StudentScreen(studentId: s.student.id)));
                          }
                        },
                        onLongPress: () => setState(() {
                          selecting = true;
                          selected.add(s.student.id);
                        }),
                      ).animate().fadeIn(delay: (15 * i.clamp(0, 20)).ms);
                    },
                  ),
          ),
        ]),
        bottomNavigationBar: selecting
            ? SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12)],
                  ),
                  child: Row(children: [
                    _bulkBtn(Icons.bookmark_add_rounded, 'حجز', AppColors.purple,
                        selected.isEmpty ? null : () => _bulkBook(all)),
                    _bulkBtn(Icons.payments_rounded, 'سداد', AppColors.green,
                        selected.isEmpty ? null : () => _bulkPay(all)),
                    _bulkBtn(Icons.inventory_2_rounded, 'تسليم', AppColors.blue,
                        selected.isEmpty ? null : () => _bulkDeliver(all)),
                  ]),
                ).animate().slideY(begin: 1, duration: 220.ms),
              )
            : null,
      ),
    );
  }

  Widget _mini(String v, String l, Color c) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(v, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 17)),
            Text(l, style: const TextStyle(fontSize: 11.5)),
          ]),
        ),
      );

  Widget _bulkBtn(IconData icon, String label, Color color, VoidCallback? onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: color, padding: EdgeInsets.zero),
            onPressed: onTap,
            icon: Icon(icon, size: 20),
            label: Text(label),
          ),
        ),
      );

  List<StudentSummary> _sel(List<StudentSummary> all) => all.where((s) => selected.contains(s.student.id)).toList();

  void _done(String msg) {
    setState(() {
      selecting = false;
      selected.clear();
    });
    toast(context, msg);
  }

  Future<void> _bulkPay(List<StudentSummary> all) async {
    final st = context.read<AppState>();
    final targets = _sel(all).where((s) => s.remaining > 0.001).toList();
    if (targets.isEmpty) {
      toast(context, 'الطلاب المحددين مش عليهم فلوس', type: ToastType.info);
      return;
    }
    final sum = targets.fold(0.0, (a, s) => a + s.remaining);
    final ok = await confirm(context, 'تسجيل سداد كامل',
        'هيتسجل إن ${targets.length} طالب دفعوا الباقي عليهم بالكامل\nالإجمالي: ${Ar.money(sum)}',
        ok: 'تسجيل السداد');
    if (!ok) return;
    final now = DateTime.now();
    for (final s in targets) {
      await st.db.addPayment(st.termId!, s.student.id, s.remaining, now, 'سداد جماعي');
    }
    await st.reload();
    if (mounted) _done('تم تسجيل سداد ${targets.length} طالب');
  }

  Future<void> _bulkDeliver(List<StudentSummary> all) async {
    final st = context.read<AppState>();
    final map = await st.db.enrollmentsByStudent(st.termId!);
    final subs = st.subjects.where((x) => x.appliesTo(widget.group.grade, widget.group.spec)).toList();
    if (!mounted) return;
    final chosen = await _pickSubjects(context, subs, title: 'تسليم أي مذكرات؟', button: 'تسليم');
    if (chosen == null || chosen.isEmpty) return;
    final ids = <int>[];
    for (final id in selected) {
      for (final e in map[id] ?? const <Enrollment>[]) {
        if (!e.received && chosen.contains(e.subjectId)) ids.add(e.id);
      }
    }
    if (ids.isEmpty) {
      if (mounted) toast(context, 'مفيش مذكرات محجوزة ولم تُسلّم للطلاب دول', type: ToastType.info);
      return;
    }
    await st.db.setReceived(ids, true);
    await st.reload();
    if (mounted) _done('تم تسليم ${ids.length} مذكرة');
  }

  Future<void> _bulkBook(List<StudentSummary> all) async {
    final st = context.read<AppState>();
    final subs = st.subjects.where((x) => x.appliesTo(widget.group.grade, widget.group.spec)).toList();
    if (subs.isEmpty) {
      toast(context, 'مفيش مواد مسجلة للمجموعة دي', type: ToastType.warning);
      return;
    }
    final res = await showModalBottomSheet<(Set<int>, bool, bool)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BulkBookSheet(subjects: subs, count: selected.length),
    );
    if (res == null) return;
    final (chosen, pay, receive) = res;
    final map = await st.db.enrollmentsByStudent(st.termId!);
    var n = 0;
    final now = DateTime.now();
    for (final id in selected) {
      final have = (map[id] ?? const <Enrollment>[]).map((e) => e.subjectId).toSet();
      final newSubs = subs.where((x) => chosen.contains(x.id) && !have.contains(x.id)).toList();
      if (newSubs.isEmpty) continue;
      final amount = pay ? newSubs.fold(0.0, (a, x) => a + x.price) : 0.0;
      n += await st.db.book(
          termId: st.termId!,
          studentId: id,
          subjects: newSubs,
          received: receive,
          payAmount: amount,
          payNote: 'حجز جماعي',
          date: now);
    }
    await st.reload();
    if (mounted) _done('تم حجز $n مذكرة لـ ${selected.length} طالب');
  }
}

Future<Set<int>?> _pickSubjects(BuildContext context, List<Subject> subs,
    {required String title, required String button}) {
  final sel = subs.map((e) => e.id).toSet();
  return showModalBottomSheet<Set<int>>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final s in subs)
                CheckboxListTile(
                  value: sel.contains(s.id),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  onChanged: (v) => set(() => v! ? sel.add(s.id) : sel.remove(s.id)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(c, sel), child: Text(button)),
            ),
          ),
        ]),
      ),
    ),
  );
}

class _BulkBookSheet extends StatefulWidget {
  final List<Subject> subjects;
  final int count;
  const _BulkBookSheet({required this.subjects, required this.count});
  @override
  State<_BulkBookSheet> createState() => _BulkBookSheetState();
}

class _BulkBookSheetState extends State<_BulkBookSheet> {
  final sel = <int>{};
  BookStatus status = BookStatus.bookOnly;
  @override
  Widget build(BuildContext context) {
    final total = widget.subjects.where((s) => sel.contains(s.id)).fold(0.0, (a, s) => a + s.price);
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('حجز جماعي لـ ${widget.count} طالب', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final s in widget.subjects)
              CheckboxListTile(
                value: sel.contains(s.id),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                secondary: Text(Ar.money(s.price), style: const TextStyle(fontWeight: FontWeight.w800)),
                onChanged: (v) => setState(() => v! ? sel.add(s.id) : sel.remove(s.id)),
              ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (v, l) in [
                (BookStatus.bookOnly, 'حجز فقط'),
                (BookStatus.paid, 'دفعوا'),
                (BookStatus.paidReceived, 'دفعوا واستلموا'),
                (BookStatus.receivedUnpaid, 'استلموا ولم يدفعوا'),
              ])
                ChoiceChip(label: Text(l), selected: status == v, onSelected: (_) => setState(() => status = v)),
            ]),
            const SizedBox(height: 8),
            Text('الطالب اللي حاجز مادة قبل كده مش هتتكرر عليه. سعر المجموعة للطالب: ${Ar.money(total)}',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: sel.isEmpty
                  ? null
                  : () => Navigator.pop(context, (
                        sel,
                        status == BookStatus.paid || status == BookStatus.paidReceived,
                        status == BookStatus.paidReceived || status == BookStatus.receivedUnpaid,
                      )),
              child: const Text('حفظ الحجز الجماعي'),
            ),
          ),
        ),
      ]),
    );
  }
}
