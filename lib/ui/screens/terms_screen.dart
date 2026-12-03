import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('الترمات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTerm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('ترم جديد'),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text('كل ترم ليه حساباته ومواده وحجوزاته ومصروفاته لوحده. الطلاب مشتركين بين كل الترمات.'),
        ),
        for (final t in st.terms)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                onTap: () async {
                  await st.selectTerm(t.id);
                  if (context.mounted) {
                    Navigator.pop(context);
                    toast(context, 'تم التحويل إلى ${t.name}', type: ToastType.info);
                  }
                },
                leading: Icon(
                  t.id == st.termId ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: t.id == st.termId ? AppColors.green : null,
                ),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('أُنشئ ${Ar.date(t.createdAt)}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'rename') {
                      final name = await _askName(context, t.name);
                      if (name != null) {
                        await st.db.renameTerm(t.id, name);
                        await st.refreshTerms();
                      }
                    } else if (v == 'delete') {
                      if (st.terms.length == 1) {
                        toast(context, 'لازم يفضل ترم واحد على الأقل', type: ToastType.warning);
                        return;
                      }
                      final ok = await confirm(context, 'حذف ${t.name}؟',
                          'هيتم حذف كل المواد والحجوزات والدفعات والمصروفات الخاصة بالترم ده نهائياً.',
                          ok: 'حذف', danger: true);
                      if (ok && context.mounted && await requireAuth(context, reason: 'تأكيد حذف الترم')) {
                        await st.db.deleteTerm(t.id);
                        await st.refreshTerms();
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('إعادة تسمية')),
                    PopupMenuItem(value: 'delete', child: Text('حذف', style: TextStyle(color: AppColors.red))),
                  ],
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Future<String?> _askName(BuildContext context, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('اسم الترم'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(d, c.text.trim().isEmpty ? null : c.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
  }

  Future<void> _addTerm(BuildContext context) async {
    final st = context.read<AppState>();
    final c = TextEditingController(text: 'الترم الثاني');
    var copy = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('ترم جديد'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'اسم الترم')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: copy,
              onChanged: (v) => set(() => copy = v!),
              title: const Text('انسخ المواد والأسعار من الترم الحالي'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('إنشاء')),
          ],
        ),
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    final id = await st.db.addTerm(c.text.trim(), copySubjectsFrom: copy ? st.termId : null);
    st.terms = await st.db.terms();
    await st.selectTerm(id);
    if (context.mounted) toast(context, 'تم إنشاء ${c.text.trim()}');
  }
}
