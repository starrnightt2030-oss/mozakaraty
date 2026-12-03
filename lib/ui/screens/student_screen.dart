import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'subjects_screen.dart';

class _StudentData {
  final StudentSummary summary;
  final List<Enrollment> enrollments;
  final List<Payment> payments;
  final List<Discount> discounts;
  _StudentData(this.summary, this.enrollments, this.payments, this.discounts);
}

class StudentScreen extends StatelessWidget {
  final int studentId;
  const StudentScreen({super.key, required this.studentId});

  Future<_StudentData?> _load(AppState st) async {
    final tid = st.termId!;
    final s = await st.db.summary(tid, studentId);
    if (s == null) return null;
    return _StudentData(
      s,
      await st.db.enrollments(tid, studentId),
      await st.db.payments(tid, studentId: studentId),
      await st.db.discounts(tid, studentId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return FutureBuilder<_StudentData?>(
      key: ValueKey(st.version),
      future: _load(st),
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) {
          return Scaffold(
            appBar: AppBar(),
            body: snap.connectionState == ConnectionState.done
                ? const EmptyState(icon: Icons.person_off_rounded, title: 'الطالب غير موجود')
                : const Center(child: CircularProgressIndicator()),
          );
        }
        return _StudentView(d: d);
      },
    );
  }
}

class _StudentView extends StatelessWidget {
  final _StudentData d;
  const _StudentView({required this.d});

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final s = d.summary;
    final stu = s.student;
    final pending = d.enrollments.where((e) => !e.received).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('حساب الطالب'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                await showStudentEditor(context, student: stu);
              } else if (v == 'delete') {
                final ok = await confirm(context, 'حذف الطالب؟',
                    'هيتم حذف ${stu.name} وكل حجوزاته ودفعاته في كل الترمات. لا يمكن التراجع.',
                    ok: 'حذف', danger: true);
                if (ok && context.mounted && await requireAuth(context, reason: 'تأكيد الحذف')) {
                  await st.db.deleteStudent(stu.id);
                  await st.reload();
                  if (context.mounted) {
                    Navigator.pop(context);
                    toast(context, 'تم حذف الطالب', type: ToastType.info);
                  }
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('تعديل البيانات'))),
              PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                      leading: Icon(Icons.delete_rounded, color: AppColors.red),
                      title: Text('حذف الطالب', style: TextStyle(color: AppColors.red)))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          _header(context, s).animate().fadeIn().slideY(begin: 0.05),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              flex: 3,
              child: FilledButton.icon(
                onPressed: () => showBookingSheet(context, s, d.enrollments),
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text('حجز مواد'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                onPressed: s.hasBooking ? () => showPaymentSheet(context, s) : null,
                icon: const Icon(Icons.payments_rounded),
                label: const Text('تسجيل دفعة'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'خصم / إعفاء',
              onPressed: s.hasBooking ? () => showDiscountSheet(context, s) : null,
              icon: const Icon(Icons.volunteer_activism_rounded),
            ),
          ]),
          SectionTitle('المذكرات المحجوزة (${d.enrollments.length})',
              trailing: pending.isEmpty
                  ? null
                  : TextButton.icon(
                      onPressed: () async {
                        await st.db.setReceived(pending.map((e) => e.id).toList(), true);
                        await st.reload();
                        if (context.mounted) toast(context, 'تم تسليم ${pending.length} مذكرة');
                      },
                      icon: const Icon(Icons.done_all_rounded),
                      label: const Text('تسليم الكل'),
                    )),
          if (d.enrollments.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  const Icon(Icons.menu_book_outlined, size: 40, color: Colors.grey),
                  const SizedBox(height: 8),
                  const Text('لسه محجزش أي مذكرة', style: TextStyle(fontWeight: FontWeight.w700)),
                  TextButton(
                      onPressed: () => showBookingSheet(context, s, d.enrollments), child: const Text('احجز دلوقتي')),
                ]),
              ),
            )
          else
            Card(
              child: Column(children: [
                for (final e in d.enrollments) _EnrollmentTile(e: e),
              ]),
            ),
          if (d.payments.isNotEmpty) ...[
            SectionTitle('سجل الدفعات (${d.payments.length})'),
            Card(
              child: Column(children: [
                for (final p in d.payments)
                  ListTile(
                    leading: const CircleAvatar(
                        backgroundColor: Color(0x221E9E5A),
                        child: Icon(Icons.south_west_rounded, color: AppColors.green)),
                    title: Text(Ar.money(p.amount),
                        style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)),
                    subtitle: Text([Ar.dateTime(p.date), if (p.note.isNotEmpty) p.note].join(' • ')),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (await confirm(context, 'حذف الدفعة؟', 'هيتم حذف دفعة ${Ar.money(p.amount)}',
                            ok: 'حذف', danger: true)) {
                          await st.db.deletePayment(p.id);
                          await st.reload();
                          if (context.mounted) toast(context, 'تم حذف الدفعة', type: ToastType.info);
                        }
                      },
                    ),
                  ),
              ]),
            ),
          ],
          if (d.discounts.isNotEmpty) ...[
            const SectionTitle('الخصومات والإعفاءات'),
            Card(
              child: Column(children: [
                for (final x in d.discounts)
                  ListTile(
                    leading: const CircleAvatar(
                        backgroundColor: Color(0x22E9A72B),
                        child: Icon(Icons.volunteer_activism_rounded, color: AppColors.gold)),
                    title: Text('${Ar.money(x.amount)} • ${x.reason}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(Ar.date(x.date)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (await confirm(context, 'إلغاء الخصم؟', x.reason, ok: 'حذف', danger: true)) {
                          await st.db.deleteDiscount(x.id);
                          await st.reload();
                        }
                      },
                    ),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _header(BuildContext context, StudentSummary s) {
    Widget stat(String label, double v, Color color) => Expanded(
          child: Column(children: [
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
            const SizedBox(height: 2),
            FittedBox(
                child: Text(Ar.money(v),
                    style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18))),
          ]),
        );
    final dp = deliverPill(s);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(24)),
      child: Column(children: [
        Row(children: [
          StudentAvatar(s.student.name, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.student.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              Text('${s.student.spec} • ${Ar.grade(s.student.grade)}${s.student.serial > 0 ? ' • م ${s.student.serial}' : ''}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration:
              BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            stat('المستحق', s.due, Colors.white),
            stat('المدفوع', s.paid, const Color(0xFF9CF0C2)),
            stat('الباقي', s.remaining, s.remaining > 0 ? const Color(0xFFFFB4A8) : const Color(0xFF9CF0C2)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: payPill(s)),
          const SizedBox(width: 6),
          if (dp != null)
            Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: dp),
          const Spacer(),
          if (s.discount > 0)
            Text('خصم ${Ar.money(s.discount)}',
                style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      ]),
    );
  }
}

class _EnrollmentTile extends StatelessWidget {
  final Enrollment e;
  const _EnrollmentTile({required this.e});
  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    return ListTile(
      onTap: () async {
        await st.db.setReceived([e.id], !e.received);
        await st.reload();
        if (context.mounted) {
          toast(context, e.received ? 'تم إلغاء استلام ${e.subjectName}' : 'تم تسليم ${e.subjectName}',
              type: e.received ? ToastType.info : ToastType.success);
        }
      },
      onLongPress: () async {
        if (await confirm(context, 'إلغاء حجز المادة؟', 'هيتم إلغاء حجز ${e.subjectName} لهذا الطالب.',
            ok: 'إلغاء الحجز', danger: true)) {
          await st.db.deleteEnrollment(e.id);
          await st.reload();
          if (context.mounted) toast(context, 'تم إلغاء الحجز', type: ToastType.info);
        }
      },
      leading: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: e.received ? AppColors.blue : AppColors.orange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(e.received ? Icons.check_rounded : Icons.hourglass_top_rounded,
            color: e.received ? Colors.white : AppColors.orange),
      ),
      title: Text(e.subjectName, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(e.received
          ? 'استلم ${Ar.dateTime(e.receivedAt!)}'
          : 'حجز ${Ar.date(e.bookedAt)} • اضغط للتسليم'),
      trailing: Text(Ar.money(e.price), style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}

// ======================= الحجز =======================

enum BookStatus { bookOnly, paid, paidReceived, receivedUnpaid }

Future<void> showBookingSheet(BuildContext context, StudentSummary s, List<Enrollment> existing) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BookingSheet(s: s, existing: existing),
    );

class _BookingSheet extends StatefulWidget {
  final StudentSummary s;
  final List<Enrollment> existing;
  const _BookingSheet({required this.s, required this.existing});
  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  final selected = <int>{};
  BookStatus status = BookStatus.paidReceived;
  final amount = TextEditingController();
  bool amountEdited = false;
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final booked = widget.existing.map((e) => e.subjectId).toSet();
    final subs = st.subjectsFor(widget.s.student);
    final available = subs.where((x) => !booked.contains(x.id)).toList();
    final stockMap = {for (final x in st.stock) x.subject.id: x};
    final total = available.where((x) => selected.contains(x.id)).fold(0.0, (a, x) => a + x.price);
    final pays = status == BookStatus.paid || status == BookStatus.paidReceived;
    if (!amountEdited) amount.text = Ar.num0(total).replaceAll(',', '');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('حجز مذكرات', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                Text(widget.s.student.name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ]),
            ),
            if (available.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  if (selected.length == available.length) {
                    selected.clear();
                  } else {
                    selected.addAll(available.map((e) => e.id));
                  }
                }),
                child: Text(selected.length == available.length ? 'إلغاء الكل' : 'اختيار الكل'),
              ),
          ]),
        ),
        if (subs.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const Text('مفيش مواد مسجلة لتخصص الطالب ده في الترم الحالي',
                  textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SubjectsScreen()));
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة مواد'),
              ),
            ]),
          )
        else
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final x in subs)
                  Builder(builder: (_) {
                    final already = booked.contains(x.id);
                    final stk = stockMap[x.id];
                    return CheckboxListTile(
                      value: already || selected.contains(x.id),
                      onChanged: already
                          ? null
                          : (v) => setState(() {
                                amountEdited = false;
                                v! ? selected.add(x.id) : selected.remove(x.id);
                              }),
                      controlAffinity: ListTileControlAffinity.leading,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      title: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(already
                          ? 'محجوزة بالفعل'
                          : stk != null && stk.printed > 0
                              ? 'في المخزن: ${stk.inStock}'
                              : 'لم يُسجل مخزون'),
                      secondary: Text(Ar.money(x.price), style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  }),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('حالة الطالب', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (v, l, ic, c) in [
                    (BookStatus.paidReceived, 'دفع واستلم', Icons.task_alt_rounded, AppColors.green),
                    (BookStatus.paid, 'دفع ولم يستلم', Icons.payments_rounded, AppColors.blue),
                    (BookStatus.receivedUnpaid, 'استلم ولم يدفع', Icons.inventory_2_rounded, AppColors.orange),
                    (BookStatus.bookOnly, 'حجز فقط', Icons.bookmark_add_rounded, AppColors.purple),
                  ])
                    ChoiceChip(
                      avatar: Icon(ic, size: 18, color: status == v ? Colors.white : c),
                      label: Text(l),
                      selected: status == v,
                      selectedColor: c,
                      labelStyle: TextStyle(
                          color: status == v ? Colors.white : null, fontWeight: FontWeight.w700, fontFamily: AppTheme.font),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => status = v),
                    ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  if (pays)
                    Expanded(
                      child: NumberField(
                        controller: amount,
                        label: 'المبلغ المدفوع',
                        suffix: 'ج',
                        onChanged: (_) => amountEdited = true,
                      ),
                    ),
                  if (pays) const SizedBox(width: 8),
                  Expanded(child: DateTile(date: date, onChanged: (d) => setState(() => date = d))),
                ]),
                if (pays)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 6),
                    child: Text('لو دفع جزء بس اكتب المبلغ، والباقي يتسجل عليه',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        if (subs.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${selected.length} مادة', style: const TextStyle(fontSize: 12)),
                    Text(Ar.money(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                  ]),
                ),
                FilledButton.icon(
                  onPressed: selected.isEmpty ? null : () => _save(st, available),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ الحجز'),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  Future<void> _save(AppState st, List<Subject> available) async {
    final chosen = available.where((x) => selected.contains(x.id)).toList();
    final pays = status == BookStatus.paid || status == BookStatus.paidReceived;
    final received = status == BookStatus.paidReceived || status == BookStatus.receivedUnpaid;
    final pay = pays ? parseNum(amount.text) : 0.0;
    // تنبيه لو المخزون مش كفاية
    if (received) {
      final out = chosen.where((x) {
        final s = st.stock.where((k) => k.subject.id == x.id).firstOrNull;
        return s != null && s.printed > 0 && s.inStock <= 0;
      }).map((e) => e.name).toList();
      if (out.isNotEmpty) {
        final go = await confirm(context, 'المخزون خلص', 'مفيش نسخ متبقية من: ${out.join('، ')}\nتكمل التسليم؟');
        if (!go) return;
      }
    }
    await st.db.book(
      termId: st.termId!,
      studentId: widget.s.student.id,
      subjects: chosen,
      received: received,
      payAmount: pay,
      payNote: 'مع الحجز',
      date: date,
    );
    await st.reload();
    if (!mounted) return;
    Navigator.pop(context);
    toast(context, 'تم حجز ${chosen.length} مادة لـ ${widget.s.student.name}');
  }
}

// ======================= الدفع =======================

Future<void> showPaymentSheet(BuildContext context, StudentSummary s) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PaymentSheet(s: s),
    );

class _PaymentSheet extends StatefulWidget {
  final StudentSummary s;
  const _PaymentSheet({required this.s});
  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  late final amount = TextEditingController(text: Ar.num0(widget.s.remaining).replaceAll(',', ''));
  final note = TextEditingController();
  DateTime date = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final s = widget.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('تسجيل دفعة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          Text('${s.student.name} • الباقي عليه ${Ar.money(s.remaining)}'),
          const SizedBox(height: 16),
          NumberField(controller: amount, label: 'المبلغ', suffix: 'ج', autofocus: true),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ActionChip(
                label: Text('الباقي كله ${Ar.num0(s.remaining)}'),
                onPressed: () => amount.text = Ar.num0(s.remaining).replaceAll(',', '')),
            if (s.remaining > 1)
              ActionChip(
                  label: Text('النص ${Ar.num0(s.remaining / 2)}'),
                  onPressed: () => amount.text = Ar.num0(s.remaining / 2).replaceAll(',', '')),
          ]),
          const SizedBox(height: 10),
          DateTile(date: date, onChanged: (d) => setState(() => date = d)),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.green),
            onPressed: () async {
              final v = parseNum(amount.text);
              if (v <= 0) {
                toast(context, 'اكتب مبلغ صحيح', type: ToastType.error);
                return;
              }
              await st.db.addPayment(st.termId!, s.student.id, v, date, note.text.trim());
              await st.reload();
              if (context.mounted) {
                Navigator.pop(context);
                toast(context, 'تم تسجيل ${Ar.money(v)} لـ ${s.student.name}');
              }
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('حفظ الدفعة'),
          ),
        ]),
      ),
    );
  }
}

// ======================= الخصم والإعفاء =======================

Future<void> showDiscountSheet(BuildContext context, StudentSummary s) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _DiscountSheet(s: s),
    );

class _DiscountSheet extends StatefulWidget {
  final StudentSummary s;
  const _DiscountSheet({required this.s});
  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  final amount = TextEditingController();
  final reason = TextEditingController();
  bool full = false;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final s = widget.s;
    final maxDisc = (s.total - s.discount - s.paid).clamp(0, double.infinity).toDouble();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('خصم أو إعفاء', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          Text('${s.student.name} • الباقي ${Ar.money(s.remaining)}'),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: full,
            onChanged: (v) => setState(() {
              full = v;
              if (v) amount.text = Ar.num0(maxDisc).replaceAll(',', '');
            }),
            title: const Text('إعفاء كامل من الباقي', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          NumberField(controller: amount, label: 'قيمة الخصم', suffix: 'ج'),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            decoration: const InputDecoration(labelText: 'السبب (مطلوب)', prefixIcon: Icon(Icons.edit_note_rounded)),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final r in ['يتيم', 'أخوات', 'ظروف خاصة', 'متفوق'])
              ActionChip(label: Text(r), onPressed: () => reason.text = r),
          ]),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.navyDark),
            onPressed: () async {
              final v = parseNum(amount.text);
              if (v <= 0) {
                toast(context, 'اكتب قيمة الخصم', type: ToastType.error);
                return;
              }
              if (reason.text.trim().isEmpty) {
                toast(context, 'اكتب سبب الخصم', type: ToastType.error);
                return;
              }
              await st.db.addDiscount(st.termId!, s.student.id, v, reason.text.trim(), DateTime.now());
              await st.reload();
              if (context.mounted) {
                Navigator.pop(context);
                toast(context, 'تم تسجيل الخصم');
              }
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('حفظ'),
          ),
        ]),
      ),
    );
  }
}

// ======================= إضافة/تعديل طالب =======================

Future<void> showStudentEditor(BuildContext context, {Student? student, GroupRef? group}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StudentEditor(student: student, group: group),
    );

class _StudentEditor extends StatefulWidget {
  final Student? student;
  final GroupRef? group;
  const _StudentEditor({this.student, this.group});
  @override
  State<_StudentEditor> createState() => _StudentEditorState();
}

class _StudentEditorState extends State<_StudentEditor> {
  late final name = TextEditingController(text: widget.student?.name ?? '');
  late GroupRef? group = widget.student?.group ?? widget.group;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final groups = st.allGroups;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.student == null ? 'إضافة طالب' : 'تعديل بيانات الطالب',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          TextField(
              controller: name,
              autofocus: widget.student == null,
              decoration: const InputDecoration(labelText: 'اسم الطالب', prefixIcon: Icon(Icons.person_rounded))),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: group?.key,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المجموعة (التخصص والصف)'),
            items: [for (final g in groups) DropdownMenuItem(value: g.key, child: Text(g.title))],
            onChanged: (v) => setState(() => group = v == null ? null : GroupRef.fromKey(v)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty || group == null) {
                toast(context, 'اكتب الاسم واختار المجموعة', type: ToastType.error);
                return;
              }
              if (widget.student == null) {
                await st.db.addStudent(name.text, group!.spec, group!.grade);
              } else {
                await st.db.updateStudent(widget.student!.id, name.text, group!.spec, group!.grade);
              }
              await st.reload();
              if (context.mounted) {
                Navigator.pop(context);
                toast(context, 'تم الحفظ');
              }
            },
            child: const Text('حفظ'),
          ),
        ]),
      ),
    );
  }
}
