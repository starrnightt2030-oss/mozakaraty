import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'alerts_screen.dart';
import 'expenses_screen.dart';
import 'group_detail_screen.dart';
import 'import_screen.dart';
import 'groups_picker_screen.dart';
import 'student_screen.dart';
import 'subjects_screen.dart';
import 'terms_screen.dart';

class DashboardScreen extends StatelessWidget {
  final void Function(bool voice) onSearch;
  final void Function(int) onTab;
  const DashboardScreen({super.key, required this.onSearch, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final setupNeeded = st.allGroups.isEmpty || st.enabledGroups.isEmpty || st.subjects.isEmpty;
    return RefreshIndicator(
      onRefresh: st.reload,
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Header(onSearch: onSearch)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          sliver: SliverList.list(children: [
            if (setupNeeded) const _SetupCard(),
            _QuickActions(onTab: onTab),
            const SectionTitle('نظرة سريعة'),
            _StatsGrid(st: st),
            if (st.bookedCount > 0) ...[
              const SectionTitle('التحصيل'),
              _CollectionChart(st: st),
            ],
            if (st.lowStock.isNotEmpty) ...[
              const SectionTitle('تنبيه المخزون'),
              ...st.lowStock.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.inventory_rounded, color: AppColors.orange),
                        title: Text(s.subject.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(s.subject.scopeLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Pill(s.inStock <= 0 ? 'نفد' : 'متبقي ${s.inStock}',
                            s.inStock <= 0 ? AppColors.red : AppColors.orange),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SubjectsScreen(initialTab: 1))),
                      ),
                    ),
                  )),
            ],
            if (st.myGroups.isNotEmpty) ...[
              SectionTitle('مجموعاتي',
                  trailing: TextButton(onPressed: () => onTab(2), child: const Text('عرض الكل'))),
              ...st.myGroups.take(6).map((g) => _GroupProgress(group: g, list: st.groupStudents(g))),
            ],
            const _RecentPayments(),
          ]),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final void Function(bool voice) onSearch;
  const _Header({required this.onSearch});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final count = st.alertsCount;
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 12, 18, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/images/logo_512.png', width: 44, height: 44)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مذكراتي',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsScreen())),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(st.term?.name ?? '',
                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 13)),
                  const Icon(Icons.expand_more_rounded, color: AppColors.gold, size: 18),
                ]),
              ),
            ]),
          ),
          _HeaderBtn(
            icon: st.balancesVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            tooltip: st.balancesVisible ? 'إخفاء الأرصدة' : 'إظهار الأرصدة',
            onTap: () async {
              if (st.balancesVisible) {
                st.setBalancesVisible(false);
              } else if (await requireAuth(context, reason: 'إظهار الأرصدة')) {
                st.setBalancesVisible(true);
              }
            },
          ),
          const SizedBox(width: 8),
          Stack(clipBehavior: Clip.none, children: [
            _HeaderBtn(
              icon: Icons.notifications_rounded,
              tooltip: 'التنبيهات',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AlertsScreen())),
            ),
            if (count > 0)
              Positioned(
                top: -4,
                left: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                      color: AppColors.red,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.navy, width: 2)),
                  child: Text(count > 99 ? '99+' : '$count',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(
                    begin: const Offset(1, 1), end: const Offset(1.12, 1.12), duration: 900.ms),
              ),
          ]),
        ]),
        const SizedBox(height: 22),
        Text('إجمالي المحصّل', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
        Money(st.totalPaid,
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 12),
        Row(children: [
          _HeaderStat(label: 'المتبقي', value: st.totalRemaining, color: const Color(0xFFFFB4A8)),
          _HeaderStat(label: 'المصروفات', value: st.expensesTotal, color: const Color(0xFFFFD98A)),
          _HeaderStat(label: 'صافي الربح', value: st.profit, color: const Color(0xFF9CF0C2)),
        ]),
        const SizedBox(height: 18),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onSearch(false),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: AppColors.navy),
                const SizedBox(width: 10),
                const Expanded(
                    child: Text('ابحث عن طالب بالاسم...', style: TextStyle(color: Colors.black45, fontSize: 15))),
                IconButton(
                  onPressed: () => onSearch(true),
                  icon: const Icon(Icons.mic_rounded, color: AppColors.gold),
                  tooltip: 'بحث بالصوت',
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _HeaderBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _HeaderBtn({required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, color: Colors.white)),
          ),
        ),
      );
}

class _HeaderStat extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _HeaderStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5)),
            FittedBox(
              child: Money(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ]),
        ),
      );
}

class _SetupCard extends StatelessWidget {
  const _SetupCard();
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    Widget step(int n, String title, String sub, bool done, VoidCallback onTap) => ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: done ? AppColors.green : AppColors.gold,
            foregroundColor: Colors.white,
            child: done ? const Icon(Icons.check_rounded) : Text('$n', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_left_rounded),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: [
            const ListTile(
              title: Text('خطوات البداية', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              subtitle: Text('3 خطوات وتبدأ تشتغل'),
            ),
            step(1, 'استيراد الطلاب من إكسيل', 'مسلسل • الاسم • التخصص • الصف', st.allGroups.isNotEmpty,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen()))),
            step(2, 'اختار المجموعات اللي بتدرّس لها', 'اللي مش مختارة مش هتظهر', st.enabledGroups.isNotEmpty,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupsPickerScreen()))),
            step(3, 'أضف المواد وأسعار المذكرات', 'لكل صف وتخصص', st.subjects.isNotEmpty,
                () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SubjectsScreen()))),
          ]),
        ),
      ).animate().fadeIn().slideY(begin: 0.1),
    );
  }
}

class _QuickActions extends StatelessWidget {
  final void Function(int) onTab;
  const _QuickActions({required this.onTab});
  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(children: [
        item(Icons.menu_book_rounded, 'المواد\nوالمخزون', AppColors.blue,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SubjectsScreen()))),
        item(Icons.receipt_long_rounded, 'المصروفات\nوالتصوير', AppColors.orange,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExpensesScreen()))),
        item(Icons.groups_rounded, 'المجموعات\nوالتسليم', AppColors.purple, () => onTab(2)),
        item(Icons.picture_as_pdf_rounded, 'التقارير\nPDF', AppColors.red, () => onTab(3)),
      ]),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final AppState st;
  const _StatsGrid({required this.st});
  @override
  Widget build(BuildContext context) {
    final booked = st.bookedCount;
    final paidAll = st.students.where((s) => s.payState == PayState.paid).length;
    final rcvAll = st.students.where((s) => s.deliverState == DeliverState.all).length;
    double pct(int a, int b) => b == 0 ? 0.0 : a / b;
    Widget tile(String label, String value, String sub, IconData icon, Color color, double? progress) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration:
                      BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: color),
                ),
                const Spacer(),
                if (progress != null)
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 4,
                      backgroundColor: color.withValues(alpha: 0.12),
                      color: color,
                    ),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.1)),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(sub, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        );
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.18,
      children: [
        tile('حجزوا مذكرات', '$booked', 'من ${st.students.length} طالب في مجموعاتك', Icons.how_to_reg_rounded,
            AppColors.navy, pct(booked, st.students.length)),
        tile('سددوا بالكامل', '$paidAll', '${(pct(paidAll, booked) * 100).round()}% من الحاجزين',
            Icons.verified_rounded, AppColors.green, pct(paidAll, booked)),
        tile('استلموا كل المذكرات', '$rcvAll', '${(pct(rcvAll, booked) * 100).round()}% من الحاجزين',
            Icons.inventory_2_rounded, AppColors.blue, pct(rcvAll, booked)),
        tile('عليهم فلوس', '${st.debtors.length}', 'لم يستلم: ${st.notReceived.length} طالب',
            Icons.warning_amber_rounded, AppColors.orange, null),
      ].animate(interval: 60.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15),
    );
  }
}

class _CollectionChart extends StatelessWidget {
  final AppState st;
  const _CollectionChart({required this.st});
  @override
  Widget build(BuildContext context) {
    final paid = st.totalPaid.clamp(0, double.infinity).toDouble();
    final rem = st.totalRemaining;
    final disc = st.totalDiscount;
    final total = paid + rem + disc;
    final visible = st.balancesVisible;
    PieChartSectionData sec(double v, Color c) => PieChartSectionData(
          value: v <= 0 ? 0.0001 : v,
          color: c,
          radius: 26,
          title: total == 0 ? '' : '${(v / total * 100).round()}%',
          titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11),
        );
    Widget legend(Color c, String l, double v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 8),
            Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(visible ? Ar.money(v) : '•••', style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          SizedBox(
            width: 130,
            height: 130,
            child: PieChart(PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 34,
              sections: [
                sec(paid, AppColors.green),
                sec(rem, AppColors.red),
                if (disc > 0) sec(disc, AppColors.gold),
              ],
            )),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(children: [
              legend(AppColors.green, 'تم تحصيله', paid),
              legend(AppColors.red, 'متبقي', rem),
              if (disc > 0) legend(AppColors.gold, 'خصومات وإعفاءات', disc),
              const Divider(height: 14),
              legend(AppColors.navy, 'إجمالي المستحق', st.totalDue),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _GroupProgress extends StatelessWidget {
  final GroupRef group;
  final List<StudentSummary> list;
  const _GroupProgress({required this.group, required this.list});
  @override
  Widget build(BuildContext context) {
    final s = GroupStats.from(group, list);
    final payP = s.bookedStudents == 0 ? 0.0 : s.fullyPaid / s.bookedStudents;
    final rcvP = s.bookedStudents == 0 ? 0.0 : s.fullyReceived / s.bookedStudents;
    Widget bar(String label, double v, Color c) => Row(children: [
          SizedBox(width: 52, child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: v, minHeight: 7, color: c, backgroundColor: c.withValues(alpha: 0.12)),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
              width: 36,
              child: Text('${(v * 100).round()}%',
                  textAlign: TextAlign.end, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800))),
        ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailScreen(group: group))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: Text(group.spec, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                Pill(Ar.grade(group.grade), AppColors.navy),
                const SizedBox(width: 6),
                Pill('${s.bookedStudents}/${s.students}', AppColors.purple, icon: Icons.person_rounded),
              ]),
              const SizedBox(height: 10),
              bar('السداد', payP, AppColors.green),
              const SizedBox(height: 6),
              bar('الاستلام', rcvP, AppColors.blue),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RecentPayments extends StatelessWidget {
  const _RecentPayments();
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return FutureBuilder<List<Payment>>(
      key: ValueKey(st.version),
      future: st.db.payments(st.termId!, limit: 6),
      builder: (context, snap) {
        final list = snap.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('آخر الدفعات'),
          Card(
            child: Column(children: [
              for (final p in list)
                ListTile(
                  dense: true,
                  leading: StudentAvatar(p.studentName ?? '', size: 36),
                  title: Text(p.studentName ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(Ar.dateTime(p.date)),
                  trailing: Money(p.amount,
                      style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w800)),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => StudentScreen(studentId: p.studentId))),
                ),
            ]),
          ),
        ]);
      },
    );
  }
}
