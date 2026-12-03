import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/auth.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class _BrandBackground extends StatelessWidget {
  final Widget child;
  const _BrandBackground({required this.child});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: AppColors.headerGradient),
          child: Stack(children: [
            Positioned(
              top: -80,
              left: -60,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: AppColors.gold.withValues(alpha: 0.10)),
              ),
            ),
            Positioned(
              bottom: -100,
              right: -80,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.05)),
              ),
            ),
            SafeArea(child: child),
          ]),
        ),
      );
}

class _Logo extends StatelessWidget {
  final double size;
  const _Logo({this.size = 120});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 12))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.22),
          child: Image.asset('assets/images/logo_512.png', width: size, height: size),
        ),
      ).animate().scale(begin: const Offset(0.85, 0.85), duration: 500.ms, curve: Curves.easeOutBack).fadeIn();
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
  }

  Future<void> _bio() async {
    final st = context.read<AppState>();
    if (!st.biometricEnabled || !st.biometricAvailable) return;
    if (await Auth.biometric('افتح مذكراتي بالبصمة')) {
      _unlocked(st);
    }
  }

  void _unlocked(AppState st) {
    st.unlock();
    if (st.alertsCount > 0) {
      Future.delayed(const Duration(milliseconds: 700), Sfx.alert);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final canBio = st.biometricEnabled && st.biometricAvailable;
    return _BrandBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const _Logo(size: 110),
            const SizedBox(height: 18),
            Text(
              st.teacherName.isEmpty ? 'أهلاً بيك' : 'أهلاً أ/ ${st.teacherName}',
              style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 26),
            PinPad(
              light: true,
              title: 'أدخل الرمز السري',
              subtitle: canBio ? 'أو استخدم البصمة' : 'لفتح التطبيق',
              onComplete: (pin) async {
                final ok = await st.checkPin(pin);
                if (ok) _unlocked(st);
                return ok;
              },
              extra: canBio
                  ? IconButton(
                      onPressed: _bio,
                      icon: const Icon(Icons.fingerprint_rounded, size: 36, color: AppColors.gold),
                    )
                  : null,
            ),
          ]),
        ),
      ),
    );
  }
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int step = 0;
  String first = '';
  final name = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    Widget body;
    if (step == 0) {
      body = Column(children: [
        const _Logo(size: 150),
        const SizedBox(height: 26),
        const Text('مرحباً بيك في مذكراتي',
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('حجز وتحصيل وتسليم المذكرات في مكان واحد',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75))),
        const SizedBox(height: 30),
        TextField(
          controller: name,
          style: const TextStyle(color: Colors.black87),
          decoration: const InputDecoration(
              labelText: 'اسم المدرس (اختياري)', prefixIcon: Icon(Icons.person_rounded), fillColor: Colors.white),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.navyDark),
            onPressed: () => setState(() => step = 1),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('ابدأ وأنشئ الرمز السري'),
          ),
        ),
      ]);
    } else {
      body = PinPad(
        key: ValueKey(step),
        light: true,
        title: step == 1 ? 'أنشئ رمز سري من 4 أرقام' : 'أعد إدخال الرمز للتأكيد',
        subtitle: step == 1 ? 'هتستخدمه لفتح التطبيق وإظهار الأرصدة' : 'لازم يكون نفس الرمز',
        onComplete: (pin) async {
          if (step == 1) {
            first = pin;
            setState(() => step = 2);
            return true;
          }
          if (pin != first) return false;
          await st.setTeacherName(name.text);
          await st.setPin(pin);
          if (st.biometricAvailable && context.mounted) {
            final yes = await confirm(context, 'تفعيل البصمة؟', 'تقدر تفتح التطبيق وتظهر الأرصدة ببصمة الإصبع بدل الرمز.',
                ok: 'فعّل البصمة');
            if (yes) await st.setBiometric(true);
          }
          st.unlock();
          Sfx.success();
          return true;
        },
      );
    }
    return _BrandBackground(
      child: Center(
        child: SingleChildScrollView(padding: const EdgeInsets.all(28), child: body),
      ),
    );
  }
}
