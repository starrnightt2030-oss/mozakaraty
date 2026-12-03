import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'student_screen.dart';
import 'subjects_screen.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final debtors = st.debtors;
    final notRcv = st.notReceived;
    final low = st.lowStock;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('التنبيهات'),
          bottom: TabBar(
            labelStyle: const TextStyle(fontFamily: AppTheme.font, fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: 'متأخرات (${debtors.length})'),
              Tab(text: 'لم يستلم (${notRcv.length})'),
              Tab(text: 'المخزون (${low.length})'),
            ],
          ),
        ),
        body: TabBarView(children: [
          _list(context, debtors, (s) => Text('باقي ${Ar.money(s.remaining)}',
              style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
              empty: 'كل الطلاب مسددين 👏'),
          _list(context, notRcv, (s) => Pill('فاضل ${s.booked - s.received} مذكرة', AppColors.orange),
              empty: 'كل الحاجزين استلموا مذكراتهم 👏'),
          low.isEmpty
              ? const EmptyState(icon: Icons.inventory_2_rounded, title: 'المخزون تمام', subtitle: 'مفيش مادة قربت تخلص')
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final s in low)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.inventory_rounded, color: AppColors.orange),
                            title: Text(s.subject.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Text('مطبوع ${s.printed} • اتسلم ${s.delivered} • محجوز ${s.booked}'),
                            trailing: Pill(s.inStock <= 0 ? 'نفد' : 'متبقي ${s.inStock}',
                                s.inStock <= 0 ? AppColors.red : AppColors.orange),
                            onTap: () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => const SubjectsScreen(initialTab: 1))),
                          ),
                        ),
                      ),
                  ],
                ),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, List<StudentSummary> list, Widget Function(StudentSummary) trailing,
      {required String empty}) {
    if (list.isEmpty) return EmptyState(icon: Icons.celebration_rounded, title: empty);
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (c, i) {
        final s = list[i];
        return Card(
          child: ListTile(
            leading: StudentAvatar(s.student.name),
            title: Text(s.student.name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(s.student.group.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: trailing(s),
            onTap: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => StudentScreen(studentId: s.student.id))),
          ),
        ).animate().fadeIn(delay: (20 * i.clamp(0, 15)).ms);
      },
    );
  }
}
