import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../services/voice.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/student_tile.dart';
import 'student_screen.dart';

enum SearchFilter { all, debt, notReceived, notBooked }

class SearchScreen extends StatefulWidget {
  final bool startVoice;
  const SearchScreen({super.key, this.startVoice = false});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final q = TextEditingController();
  final focus = FocusNode();
  bool listening = false;
  List<String> heard = []; // احتمالات الصوت، فاضية = بحث بالكتابة
  SearchFilter filter = SearchFilter.all;
  int? grade;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.startVoice) {
        _listen();
      } else {
        focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    q.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    if (listening) return;
    focus.unfocus();
    Sfx.tap();
    setState(() => listening = true);
    final alts = await Voice.listen();
    if (!mounted) return;
    setState(() => listening = false);
    if (alts == null) {
      toast(context, 'البحث الصوتي محتاج تطبيق Google على الموبايل', type: ToastType.warning);
      return;
    }
    if (alts.isEmpty) {
      toast(context, 'مسمعتش اسم، اضغط على الميكروفون وجرّب تاني', type: ToastType.info);
      return;
    }
    setState(() {
      heard = alts;
      q.text = alts.first;
      q.selection = TextSelection.collapsed(offset: q.text.length);
    });
    // لو طالب واحد بس طلع، افتحه على طول
    final st = context.read<AppState>();
    final res = _voiceResults(st.students.where(_passesFilters).toList());
    if (res.length == 1) {
      Sfx.success();
      Navigator.push(context, MaterialPageRoute(builder: (_) => StudentScreen(studentId: res.first.student.id)));
    }
  }

  bool _passesFilters(StudentSummary s) {
    if (grade != null && s.student.grade != grade) return false;
    return switch (filter) {
      SearchFilter.debt => s.remaining > 0.001,
      SearchFilter.notReceived => s.hasBooking && s.received < s.booked,
      SearchFilter.notBooked => !s.hasBooking,
      SearchFilter.all => true,
    };
  }

  /// نتايج الصوت: أقرب الأسماء لأي احتمال اتسمع، الأقرب الأول.
  List<StudentSummary> _voiceResults(List<StudentSummary> pool) {
    final scored = <(StudentSummary, double)>[];
    for (final s in pool) {
      var best = 0.0;
      for (final h in heard) {
        final v = Ar.fuzzyScore(s.student.norm, h);
        if (v > best) best = v;
      }
      if (best > 0) scored.add((s, best));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    if (scored.isEmpty) return [];
    // نخلي بس الأقرب لو في فرق واضح
    final top = scored.first.$2;
    return scored.where((e) => e.$2 >= top - 1.2).map((e) => e.$1).toList();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final pool = st.students.where(_passesFilters).toList();
    var list = heard.isNotEmpty
        ? _voiceResults(pool)
        : pool.where((s) => Ar.matches(s.student.norm, q.text)).toList();
    final total = list.length;
    if (list.length > 200) list = list.sublist(0, 200);

    Widget chip(String label, SearchFilter f) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: filter == f,
            onSelected: (_) => setState(() => filter = f),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('البحث عن طالب')),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.large(
        heroTag: 'voice',
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.navyDark,
        tooltip: 'بحث بالصوت',
        onPressed: _listen,
        child: const Icon(Icons.mic_rounded, size: 42),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: q,
            focusNode: focus,
            onChanged: (_) => setState(() => heard = []),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'اكتب اسم الطالب أو جزء منه...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (q.text.isNotEmpty)
                  IconButton(
                      onPressed: () => setState(() {
                        q.clear();
                        heard = [];
                      }), icon: const Icon(Icons.close_rounded)),
                IconButton(
                  onPressed: _listen,
                  tooltip: 'بحث بالصوت',
                  icon: listening
                      ? const Icon(Icons.graphic_eq_rounded, color: AppColors.red)
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.2, 1.2), duration: 500.ms)
                      : const Icon(Icons.mic_rounded, color: AppColors.gold),
                ),
              ]),
            ),
          ),
        ),
        if (heard.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              const Icon(Icons.record_voice_over_rounded, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('سمعت: "${heard.first}"',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(onPressed: _listen, icon: const Icon(Icons.mic_rounded), label: const Text('قول تاني')),
            ]),
          ).animate().fadeIn(),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              chip('الكل', SearchFilter.all),
              chip('عليه فلوس', SearchFilter.debt),
              chip('لم يستلم', SearchFilter.notReceived),
              chip('لم يحجز', SearchFilter.notBooked),
              const SizedBox(width: 10),
              for (final g in [1, 2, 3])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: FilterChip(
                    label: Text(Ar.gradeShort[g]!),
                    selected: grade == g,
                    onSelected: (v) => setState(() => grade = v ? g : null),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Row(children: [
            Text('$total طالب', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
        Expanded(
          child: st.enabledGroups.isEmpty
              ? const EmptyState(
                  icon: Icons.groups_rounded,
                  title: 'لسه مختارتش مجموعاتك',
                  subtitle: 'من الإعدادات ← مجموعاتي، اختار التخصصات اللي بتدرّس لها')
              : list.isEmpty
                  ? EmptyState(
                      icon: Icons.person_search_rounded,
                      title: heard.isEmpty ? 'مفيش طالب بالاسم ده' : 'ملقتش اسم قريب من اللي اتقال',
                      subtitle: heard.isEmpty
                          ? null
                          : 'اتأكد إن مجموعة الطالب مختارة في الإعدادات، أو قول الاسم الأول واسم الأب بس')
                  : ListView.separated(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (c, i) => StudentTile(
                        list[i],
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => StudentScreen(studentId: list[i].student.id))),
                      ),
                    ),
        ),
      ]),
    );
  }
}
