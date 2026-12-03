import 'package:material_ui/material_ui.dart';

import '../../core/arabic.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import 'common.dart';

class StudentTile extends StatelessWidget {
  final StudentSummary s;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool? selected; // null = بدون وضع تحديد
  final bool showGroup;
  const StudentTile(this.s,
      {super.key, this.onTap, this.onLongPress, this.selected, this.showGroup = true});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dp = deliverPill(s);
    final sel = selected == true;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: sel ? c.primary.withValues(alpha: 0.10) : Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: sel ? c.primary : (Theme.of(context).brightness == Brightness.dark ? Colors.white10 : const Color(0xFFE6EAF2)),
            width: sel ? 1.6 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            if (selected != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Icon(
                    sel ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                    key: ValueKey(sel),
                    color: sel ? c.primary : c.outline,
                  ),
                ),
              ),
            StudentAvatar(s.student.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(s.student.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                  if (s.student.serial > 0)
                    Text('#${s.student.serial}', style: TextStyle(color: c.outline, fontSize: 12)),
                ]),
                if (showGroup)
                  Text(s.student.group.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.onSurfaceVariant, fontSize: 12.5)),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  payPill(s),
                  ?dp,
                  if (s.hasBooking)
                    Pill('${s.booked} مادة • ${Ar.num0(s.due)}', AppColors.navy, icon: Icons.menu_book_rounded),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
