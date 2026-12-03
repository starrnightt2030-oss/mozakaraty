import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/arabic.dart';
import '../../core/auth.dart';
import '../../core/sound.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

enum ToastType { success, error, info, warning }

void toast(BuildContext context, String msg, {ToastType type = ToastType.success}) {
  final (icon, color) = switch (type) {
    ToastType.success => (Icons.check_circle_rounded, AppColors.green),
    ToastType.error => (Icons.error_rounded, AppColors.red),
    ToastType.warning => (Icons.warning_amber_rounded, AppColors.orange),
    ToastType.info => (Icons.info_rounded, AppColors.blue),
  };
  switch (type) {
    case ToastType.success:
      Sfx.success();
    case ToastType.error:
      Sfx.error();
    case ToastType.warning:
      Sfx.alert();
    case ToastType.info:
      Sfx.tap();
  }
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    backgroundColor: color,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    duration: const Duration(milliseconds: 2600),
    content: Row(children: [
      Icon(icon, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(
          child: Text(msg,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontFamily: AppTheme.font))),
    ]),
  ));
}

Future<bool> confirm(BuildContext context, String title, String body,
    {String ok = 'تأكيد', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// يطلب البصمة (لو مفعلة) أو الرمز السري. يرجع true لو اتأكد.
Future<bool> requireAuth(BuildContext context, {String reason = 'تأكيد الهوية'}) async {
  final st = context.read<AppState>();
  if (!st.hasPin) return true;
  if (st.biometricEnabled && st.biometricAvailable) {
    final ok = await Auth.biometric(reason);
    if (ok) return true;
  }
  if (!context.mounted) return false;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: PinPad(
        title: reason,
        subtitle: 'أدخل الرمز السري',
        onComplete: (pin) async {
          final good = await st.checkPin(pin);
          if (good && c.mounted) Navigator.pop(c, true);
          return good;
        },
      ),
    ),
  );
  return ok ?? false;
}

/// لوحة إدخال الرمز السري.
class PinPad extends StatefulWidget {
  final String title;
  final String? subtitle;
  final int length;
  final Future<bool> Function(String pin) onComplete;
  final Widget? extra;
  final bool light;
  const PinPad({
    super.key,
    required this.title,
    this.subtitle,
    this.length = 4,
    required this.onComplete,
    this.extra,
    this.light = false,
  });
  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String pin = '';
  bool error = false;
  bool busy = false;

  Future<void> _press(String d) async {
    if (busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      error = false;
      if (d == '<') {
        if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
      } else if (pin.length < widget.length) {
        pin += d;
      }
    });
    if (pin.length == widget.length) {
      busy = true;
      final ok = await widget.onComplete(pin);
      busy = false;
      if (!mounted) return;
      if (!ok) {
        Sfx.error();
        setState(() {
          error = true;
          pin = '';
        });
      } else {
        setState(() => pin = '');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.light ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final dots = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(widget.length, (i) {
        final filled = i < pin.length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.symmetric(horizontal: 9),
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: error ? AppColors.red : (filled ? AppColors.gold : Colors.transparent),
            border: Border.all(color: error ? AppColors.red : fg.withValues(alpha: 0.5), width: 2),
          ),
        );
      }),
    );
    Widget key(String d, {IconData? icon}) => SizedBox(
          width: 78,
          height: 66,
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: fg,
              shape: const CircleBorder(),
            ),
            onPressed: () => _press(d),
            child: icon != null
                ? Icon(icon, size: 26)
                : Text(d, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(widget.title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
      if (widget.subtitle != null) ...[
        const SizedBox(height: 4),
        Text(error ? 'الرمز غير صحيح، حاول تاني' : widget.subtitle!,
            style: TextStyle(color: error ? AppColors.red : fg.withValues(alpha: 0.7))),
      ],
      const SizedBox(height: 22),
      error ? dots.animate().shake(hz: 5, duration: 380.ms) : dots,
      const SizedBox(height: 22),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final row in [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9']
          ])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: row.map((d) => key(d)).toList()),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(width: 78, height: 66, child: widget.extra),
            key('0'),
            key('<', icon: Icons.backspace_outlined),
          ]),
        ]),
      ),
    ]);
  }
}

/// مبلغ ممكن يستخبى لما الأرصدة تكون مخفية.
class Money extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final bool hideable;
  const Money(this.value, {super.key, this.style, this.hideable = true});
  @override
  Widget build(BuildContext context) {
    final visible = !hideable || context.select<AppState, bool>((s) => s.balancesVisible);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Text(visible ? Ar.money(value) : '•••••', key: ValueKey(visible), style: style),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

Pill payPill(StudentSummary s) => switch (s.payState) {
      PayState.none => const Pill('غير محجوز', Colors.grey, icon: Icons.remove_circle_outline),
      PayState.paid => const Pill('خالص', AppColors.green, icon: Icons.verified_rounded),
      PayState.partial => Pill('باقي ${Ar.num0(s.remaining)}', AppColors.orange, icon: Icons.timelapse_rounded),
      PayState.unpaid => const Pill('لم يدفع', AppColors.red, icon: Icons.money_off_rounded),
    };

Pill? deliverPill(StudentSummary s) => switch (s.deliverState) {
      DeliverState.none => null,
      DeliverState.all => const Pill('استلم', AppColors.blue, icon: Icons.inventory_2_rounded),
      DeliverState.partial =>
        Pill('استلم ${s.received}/${s.booked}', AppColors.purple, icon: Icons.inventory_2_outlined),
      DeliverState.nothing => const Pill('لم يستلم', AppColors.orange, icon: Icons.pending_actions_rounded),
    };

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
            child: Icon(icon, size: 48, color: c.primary),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.08),
    );
  }
}

class StudentAvatar extends StatelessWidget {
  final String name;
  final double size;
  const StudentAvatar(this.name, {super.key, this.size = 44});
  static const _colors = [
    AppColors.navy,
    AppColors.blue,
    AppColors.purple,
    Color(0xFF0E8A7E),
    Color(0xFFB4532A),
    Color(0xFF6B4F1D),
  ];
  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final letter = t.isEmpty ? '?' : t.characters.first;
    final color = _colors[t.hashCode.abs() % _colors.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.75)]),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(letter,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42, height: 1.2)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Row(children: [
          Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
          ?trailing,
        ]),
      );
}

/// إدخال رقم (مبلغ أو كمية).
class NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? suffix;
  final bool decimal;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  const NumberField(
      {super.key,
      required this.controller,
      required this.label,
      this.suffix,
      this.decimal = true,
      this.onChanged,
      this.autofocus = false});
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.٠-٩]' : r'[0-9٠-٩]'))],
        onChanged: onChanged,
        decoration: InputDecoration(labelText: label, suffixText: suffix),
      );
}

double parseNum(String s) => double.tryParse(Ar.normalize(s)) ?? 0;

Future<DateTime?> pickDate(BuildContext context, DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

class DateTile extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final String label;
  const DateTile({super.key, required this.date, required this.onChanged, this.label = 'التاريخ'});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final d = await pickDate(context, date);
          if (d != null) {
            final n = DateTime.now();
            onChanged(DateTime(d.year, d.month, d.day, n.hour, n.minute));
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.event_rounded)),
          child: Text(Ar.date(date)),
        ),
      );
}
