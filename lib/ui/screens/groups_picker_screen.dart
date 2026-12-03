import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'import_screen.dart';

class GroupsPickerScreen extends StatefulWidget {
  const GroupsPickerScreen({super.key});
  @override
  State<GroupsPickerScreen> createState() => _GroupsPickerScreenState();
}

class _GroupsPickerScreenState extends State<GroupsPickerScreen> {
  late Set<String> sel = {...context.read<AppState>().enabledGroups};

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final groups = st.allGroups;
    final grades = groups.map((g) => g.grade).toSet().toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('المجموعات اللي بتدرّس لها')),
      body: groups.isEmpty
          ? EmptyState(
              icon: Icons.upload_file_rounded,
              title: 'لسه مفيش طلاب',
              subtitle: 'استورد ملف الإكسيل والتطبيق هيقسمهم لمجموعات',
              action: FilledButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
                child: const Text('استيراد من إكسيل'),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
              const Padding(
                padding: EdgeInsets.all(4),
                child: Text('المجموعات اللي هتختارها بس هي اللي هتظهر في البحث والقوائم والتقارير.'),
              ),
              for (final g in grades) ...[
                SectionTitle(Ar.grade(g),
                    trailing: TextButton(
                      onPressed: () => setState(() {
                        final keys = groups.where((x) => x.grade == g).map((x) => x.key);
                        if (keys.every(sel.contains)) {
                          sel.removeAll(keys);
                        } else {
                          sel.addAll(keys);
                        }
                      }),
                      child: const Text('الكل'),
                    )),
                Card(
                  child: Column(children: [
                    for (final x in groups.where((x) => x.grade == g))
                      CheckboxListTile(
                        value: sel.contains(x.key),
                        onChanged: (v) => setState(() => v! ? sel.add(x.key) : sel.remove(x.key)),
                        title: Text(x.spec, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${st.groupCounts[x.key] ?? 0} طالب'),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                  ]),
                ),
              ],
            ]),
      bottomNavigationBar: groups.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: () async {
                    await st.setEnabledGroups(sel);
                    if (context.mounted) {
                      Navigator.pop(context);
                      toast(context, 'تم حفظ ${sel.length} مجموعة');
                    }
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text('حفظ (${sel.length} مجموعة)'),
                ),
              ),
            ),
    );
  }
}
