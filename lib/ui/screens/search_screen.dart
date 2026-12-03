import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/arabic.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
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
  final speech = SpeechToText();
  bool listening = false;
  bool speechReady = false;
  String? localeId;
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
    speech.cancel();
    q.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<bool> _initSpeech() async {
    if (speechReady) return true;
    try {
      speechReady = await speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) setState(() => listening = false);
        },
        onError: (e) {
          if (mounted) setState(() => listening = false);
        },
      );
      if (speechReady) {
        final locales = await speech.locales();
        final ar = locales.where((l) => l.localeId.toLowerCase().startsWith('ar')).toList();
        localeId = (ar.where((l) => l.localeId.contains('EG')).firstOrNull ?? ar.firstOrNull)?.localeId ?? 'ar_EG';
      }
    } catch (_) {
      speechReady = false;
    }
    return speechReady;
  }

  Future<void> _listen() async {
    if (listening) {
      await speech.stop();
      setState(() => listening = false);
      return;
    }
    if (!await _initSpeech()) {
      if (mounted) {
        toast(context, 'البحث الصوتي غير متاح على الجهاز ده أو محتاج إذن الميكروفون', type: ToastType.warning);
      }
      return;
    }
    Sfx.tap();
    setState(() => listening = true);
    await speech.listen(
      onResult: (r) {
        setState(() {
          q.text = r.recognizedWords;
          q.selection = TextSelection.collapsed(offset: q.text.length);
          if (r.finalResult) listening = false;
        });
      },
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
        cancelOnError: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final query = q.text;
    var list = st.students.where((s) {
      if (grade != null && s.student.grade != grade) return false;
      switch (filter) {
        case SearchFilter.debt:
          if (s.remaining <= 0.001) return false;
        case SearchFilter.notReceived:
          if (!(s.hasBooking && s.received < s.booked)) return false;
        case SearchFilter.notBooked:
          if (s.hasBooking) return false;
        case SearchFilter.all:
      }
      return Ar.matches(s.student.norm, query);
    }).toList();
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
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: q,
            focusNode: focus,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'اكتب اسم الطالب أو جزء منه...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (q.text.isNotEmpty)
                  IconButton(
                      onPressed: () => setState(() => q.clear()), icon: const Icon(Icons.close_rounded)),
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
        if (listening)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: AppColors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: const Row(children: [
              Icon(Icons.mic_rounded, color: AppColors.red),
              SizedBox(width: 8),
              Text('بسمعك... قول اسم الطالب', style: TextStyle(fontWeight: FontWeight.w700)),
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
                  ? const EmptyState(icon: Icons.person_search_rounded, title: 'مفيش طالب بالاسم ده')
                  : ListView.separated(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
