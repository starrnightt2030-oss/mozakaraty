import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'group_detail_screen.dart';
import 'groups_picker_screen.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final groups = st.myGroups;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مجموعاتي'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupsPickerScreen())),
            icon: const Icon(Icons.tune_rounded),
            label: const Text('اختيار المجموعات'),
          ),
        ],
      ),
      body: groups.isEmpty
          ? EmptyState(
              icon: Icons.groups_rounded,
              title: 'مفيش مجموعات مختارة',
              subtitle: st.allGroups.isEmpty ? 'استورد ملف الطلاب الأول' : 'اختار التخصصات اللي بتدرّس لها',
              action: FilledButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupsPickerScreen())),
                child: const Text('اختيار المجموعات'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final g in [1, 2, 3, 4, 5, 6])
                  if (groups.any((x) => x.grade == g)) ...[
                    SectionTitle(Ar.grade(g)),
                    ...groups.where((x) => x.grade == g).toList().asMap().entries.map((e) =>
                        _GroupCard(stats: GroupStats.from(e.value, st.groupStudents(e.value)))
                            .animate()
                            .fadeIn(delay: (40 * e.key).ms)
                            .slideX(begin: -0.05)),
                  ],
              ],
            ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final GroupStats stats;
  const _GroupCard({required this.stats});
  @override
  Widget build(BuildContext context) {
    final s = stats;
    Widget metric(String v, String l, Color c) => Expanded(
          child: Column(children: [
            Text(v, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: c)),
            Text(l, style: const TextStyle(fontSize: 11.5)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailScreen(group: s.group))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.engineering_rounded, color: AppColors.navy),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.group.spec, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('${s.students} طالب • ${Ar.grade(s.group.grade)}',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_left_rounded),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                metric('${s.bookedStudents}', 'حجزوا', AppColors.navy),
                metric('${s.fullyPaid}', 'سددوا', AppColors.green),
                metric('${s.fullyReceived}', 'استلموا', AppColors.blue),
                metric(Ar.num0(s.remaining), 'متبقي', AppColors.red),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
