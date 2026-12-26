import 'package:flutter/material.dart';

import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';

/// Clean Japanese stationery surface matching ReZyLife with P3R / P5R hero art.
class StationerySurface extends StatelessWidget {
  const StationerySurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.showPersonaRibbon = false,
    this.backgroundColor,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool showPersonaRibbon;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final isP5 = tokens.preset == PersonaThemePreset.shibuya;
    final effectiveRadius = isP5 ? radius - 2 : radius;
    final defaultBg = showPersonaRibbon
        ? tokens.surface.withOpacity(tokens.isDark ? 0.82 : 0.84)
        : tokens.surface.withOpacity(tokens.isDark ? 0.74 : 0.78);

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBg,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: Border.all(
          color: borderColor ??
              (isP5 && showPersonaRibbon
                  ? tokens.accent.withOpacity(0.55)
                  : tokens.border),
          width: isP5 && showPersonaRibbon ? 1.35 : 1.15,
        ),
        boxShadow: isP5 && showPersonaRibbon
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  offset: const Offset(0, 6),
                  blurRadius: 14,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(effectiveRadius - 1),
        child: Stack(
          children: [
            if (showPersonaRibbon)
              Positioned(
                top: 0,
                right: 0,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    size: const Size(124, 78),
                    painter: PersonaHeroCornerPainter(
                      preset: tokens.preset,
                      accent: tokens.accent,
                      accentSoft: tokens.accentSoft,
                      ink: tokens.ink,
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Subtle stationery stamp badge. Applies a crisp -1.5° Persona 5 slant only
/// when the Shibuya preset is active.
class PersonaStamp extends StatelessWidget {
  const PersonaStamp({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: 13.5, color: foregroundColor),
            ),
            const SizedBox(width: 4.5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foregroundColor,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.35,
                ),
          ),
        ],
      ),
    );

    if (disableAnimations) {
      return Transform.rotate(angle: tokens.stampSlantRadians, child: badge);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: tokens.stampSlantRadians),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, angle, child) =>
          Transform.rotate(angle: angle, child: child),
      child: badge,
    );
  }
}

enum EmptyArtKind { schedule, notes, tasks }

/// Japanese stationery gouache-styled vector empty state card with washi tape
/// accent that adapts smoothly to both P3R Light and P5R Dark modes.
class StationeryEmptyState extends StatelessWidget {
  const StationeryEmptyState({
    super.key,
    required this.kind,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final EmptyArtKind kind;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isP5 = tokens.preset == PersonaThemePreset.shibuya;

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
          ExcludeSemantics(
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Transform.rotate(
                  angle: isP5 ? -0.02 : 0.0,
                  child: Container(
                    width: 196,
                    height: 122,
                    decoration: BoxDecoration(
                      color: isP5 ? const Color(0xFFFAF6EE) : const Color(0xFFFBF7EE),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isP5
                            ? tokens.accent.withOpacity(0.75)
                            : tokens.border,
                        width: isP5 ? 1.5 : 1.1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14.5),
                      child: CustomPaint(
                        painter: _StationeryEmptyArtPainter(
                          kind: kind,
                          accent: tokens.accent,
                          secondary: isP5
                              ? const Color(0xFF19191E)
                              : const Color(0xFF38BDF8),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -8,
                  child: Transform.rotate(
                    angle: isP5 ? -0.05 : 0.03,
                    child: Container(
                      width: 64,
                      height: 16,
                      decoration: BoxDecoration(
                        color: tokens.accent.withOpacity(0.32),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: tokens.accent.withOpacity(0.42),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 19),
              label: Text(actionLabel!),
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _StationeryEmptyArtPainter extends CustomPainter {
  const _StationeryEmptyArtPainter({
    required this.kind,
    required this.accent,
    required this.secondary,
  });

  final EmptyArtKind kind;
  final Color accent;
  final Color secondary;

  static const _navy = Color(0xFF0F1D3A);
  static const _paper = Color(0xFFFFFFFF);
  static const _crimson = Color(0xFFE62434);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = _navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    switch (kind) {
      case EmptyArtKind.schedule:
        // Desk calendar pad.
        final pad = RRect.fromRectAndRadius(
          const Rect.fromLTWH(42, 24, 96, 76),
          const Radius.circular(8),
        );
        canvas.drawRRect(pad, Paint()..color = _paper);
        canvas.drawRRect(pad, stroke);
        // Header strip.
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            const Rect.fromLTWH(42, 24, 96, 20),
            topLeft: const Radius.circular(8),
            topRight: const Radius.circular(8),
          ),
          Paint()..color = accent,
        );
        canvas.drawLine(const Offset(42, 44), const Offset(138, 44), stroke);
        // Binding rings.
        for (final x in [60.0, 90.0, 120.0]) {
          canvas.drawLine(Offset(x, 18), Offset(x, 30), stroke..strokeWidth = 3);
        }
        stroke.strokeWidth = 1.6;
        // Grid squares.
        for (var r = 0; r < 2; r++) {
          for (var c = 0; c < 4; c++) {
            final rect = Rect.fromLTWH(53.0 + c * 19, 54.0 + r * 19, 13, 13);
            final highlight = r == 0 && c == 2;
            canvas.drawRRect(
              RRect.fromRectAndRadius(rect, const Radius.circular(3)),
              Paint()
                ..color = highlight
                    ? accent.withOpacity(0.28)
                    : const Color(0xFFEAF1FC),
            );
            if (highlight) {
              canvas.drawRRect(
                RRect.fromRectAndRadius(rect, const Radius.circular(3)),
                Paint()
                  ..color = accent
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.5,
              );
            }
          }
        }
        // Fountain pen beside pad.
        canvas.save();
        canvas.translate(158, 66);
        canvas.rotate(0.22);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -30, 8, 56),
            const Radius.circular(4),
          ),
          Paint()..color = _navy,
        );
        canvas.drawRect(
          const Rect.fromLTWH(-4, -10, 8, 6),
          Paint()..color = secondary,
        );
        canvas.restore();
        break;

      case EmptyArtKind.notes:
        // Open Hobonichi notebook.
        final left = RRect.fromRectAndCorners(
          const Rect.fromLTWH(30, 26, 60, 74),
          topLeft: const Radius.circular(6),
          bottomLeft: const Radius.circular(6),
        );
        final right = RRect.fromRectAndCorners(
          const Rect.fromLTWH(90, 26, 60, 74),
          topRight: const Radius.circular(6),
          bottomRight: const Radius.circular(6),
        );
        canvas.drawRRect(left, Paint()..color = _paper);
        canvas.drawRRect(right, Paint()..color = _paper);
        canvas.drawRRect(left, stroke);
        canvas.drawRRect(right, stroke);
        // Subtle ruled lines.
        final linePaint = Paint()
          ..color = const Color(0xFFD2DDF0)
          ..strokeWidth = 1.4;
        for (var i = 0; i < 4; i++) {
          final y = 42.0 + i * 13;
          canvas.drawLine(Offset(40, y), Offset(80, y), linePaint);
          canvas.drawLine(Offset(100, y), Offset(140, y), linePaint);
        }
        // Bookmark ribbon.
        final ribbon = Path()
          ..moveTo(90, 26)
          ..lineTo(100, 26)
          ..lineTo(100, 84)
          ..lineTo(95, 78)
          ..lineTo(90, 84)
          ..close();
        canvas.drawPath(ribbon, Paint()..color = _crimson);
        // Washi tab on right edge.
        canvas.drawRect(
          const Rect.fromLTWH(134, 48, 28, 12),
          Paint()..color = accent.withOpacity(0.85),
        );
        break;

      case EmptyArtKind.tasks:
        // Clipboard checklist.
        final board = RRect.fromRectAndRadius(
          const Rect.fromLTWH(56, 22, 84, 82),
          const Radius.circular(9),
        );
        canvas.drawRRect(board, Paint()..color = _paper);
        canvas.drawRRect(board, stroke);
        // Clip.
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(80, 14, 36, 15),
            const Radius.circular(4),
          ),
          Paint()..color = accent,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(80, 14, 36, 15),
            const Radius.circular(4),
          ),
          stroke,
        );
        // 3 checklist rows.
        for (var i = 0; i < 3; i++) {
          final y = 42.0 + i * 20;
          final box = RRect.fromRectAndRadius(
            Rect.fromLTWH(68, y, 13, 13),
            const Radius.circular(3.5),
          );
          canvas.drawRRect(
            box,
            Paint()
              ..color = i == 0 ? const Color(0xFF157A57) : Colors.transparent,
          );
          canvas.drawRRect(box, stroke..strokeWidth = 1.6);
          if (i == 0) {
            final check = Path()
              ..moveTo(71, y + 6.5)
              ..lineTo(73.8, y + 9.5)
              ..lineTo(78.5, y + 3.5);
            canvas.drawPath(
              check,
              Paint()
                ..color = Colors.white
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round,
            );
          }
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(89, y + 3.5, i == 1 ? 38 : 30, 6),
              const Radius.circular(3),
            ),
            Paint()
              ..color = i == 0
                  ? const Color(0xFF157A57).withOpacity(0.28)
                  : const Color(0xFFD2DDF0),
          );
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _StationeryEmptyArtPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.accent != accent ||
      oldDelegate.secondary != secondary;
}

/// Shared stationery confirmation dialog before deleting any record.
Future<bool> confirmDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final tokens = ReZyTokens.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: tokens.paperBg,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: FilledButton.styleFrom(backgroundColor: tokens.danger),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Clean reusable event card with calendar color bar, time range, location,
/// recurrence icon, and sync status badge.
class EventAgendaTile extends StatelessWidget {
  const EventAgendaTile({
    super.key,
    required this.event,
    this.calendarName,
    required this.onTap,
  });

  final AgendaEvent event;
  final String? calendarName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final calColor = event.color;
    final needsSync = event.syncStatus.needsSync;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: StationerySurface(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            radius: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4.5,
                  height: 46,
                  decoration: BoxDecoration(
                    color: calColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            formatEventTimeRange(event),
                            style: textTheme.labelSmall?.copyWith(
                              color: calColor,
                              fontWeight: FontWeight.w800,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                          if (event.isRecurring) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.repeat_rounded,
                              size: 13.5,
                              color: tokens.inkMuted,
                            ),
                          ],
                          const Spacer(),
                          if (needsSync)
                            PersonaStamp(
                              label: 'Pending',
                              backgroundColor: tokens.warningSoft,
                              foregroundColor: tokens.warning,
                              icon: Icons.cloud_upload_outlined,
                            )
                          else if (event.isLocal)
                            PersonaStamp(
                              label: 'Lokal',
                              backgroundColor: tokens.surfaceAlt,
                              foregroundColor: tokens.inkMuted,
                            )
                          else
                            Icon(
                              Icons.cloud_done_outlined,
                              size: 14,
                              color: tokens.positive.withOpacity(0.85),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: tokens.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (event.location.isNotEmpty ||
                          (calendarName != null && calendarName!.isNotEmpty)) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (event.location.isNotEmpty) ...[
                              Icon(
                                Icons.place_outlined,
                                size: 13,
                                color: tokens.inkMuted,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  event.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              ),
                            ],
                            if (event.location.isNotEmpty &&
                                calendarName != null &&
                                calendarName!.isNotEmpty)
                              Text(
                                ' · ',
                                style: textTheme.bodySmall
                                    ?.copyWith(color: tokens.inkMuted),
                              ),
                            if (calendarName != null &&
                                calendarName!.isNotEmpty)
                              Flexible(
                                child: Text(
                                  calendarName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tokens.inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable task checklist tile with priority chip, overdue indicator & checkbox.
class TaskCheckTile extends StatelessWidget {
  const TaskCheckTile({
    super.key,
    required this.task,
    required this.referenceDay,
    required this.onToggle,
    required this.onTap,
  });

  final TaskItem task;
  final DateTime referenceDay;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final overdue = task.isOverdueOn(referenceDay);

    final Color priorityColor = switch (task.priority) {
      TaskPriority.high => tokens.danger,
      TaskPriority.medium => tokens.accent,
      TaskPriority.low => tokens.inkMuted,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: StationerySurface(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        radius: 14,
        borderColor: overdue ? tokens.danger.withOpacity(0.45) : null,
        child: Row(
          children: [
            IconButton(
              onPressed: onToggle,
              tooltip:
                  task.isCompleted ? 'Tandai belum selesai' : 'Tandai selesai',
              icon: Icon(
                task.isCompleted
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: task.isCompleted ? tokens.positive : priorityColor,
                size: 24,
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge?.copyWith(
                          color: task.isCompleted ? tokens.inkMuted : tokens.ink,
                          fontWeight: FontWeight.w700,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (overdue)
                            Text(
                              'Terlambat',
                              style: textTheme.labelSmall?.copyWith(
                                color: tokens.danger,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          if (task.dueMinutes != null)
                            Text(
                              formatMinutesHm(task.dueMinutes!),
                              style: textTheme.labelSmall?.copyWith(
                                color: overdue ? tokens.danger : tokens.inkMuted,
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                          if (task.priority == TaskPriority.high &&
                              !task.isCompleted)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.dangerSoft,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                'Penting',
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: tokens.danger,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          if (task.reminderMinutes != null &&
                              !task.isCompleted)
                            Icon(
                              Icons.notifications_active_outlined,
                              size: 13,
                              color: tokens.inkMuted,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable daily journal note preview card with mood stamp & tag.
class DailyNoteCard extends StatelessWidget {
  const DailyNoteCard({
    super.key,
    required this.note,
    required this.onTap,
    this.showDate = false,
  });

  final DailyNote note;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: StationerySurface(
            padding: const EdgeInsets.all(14),
            radius: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PersonaStamp(
                      label: note.mood.label,
                      backgroundColor: note.mood.accentColor.withOpacity(0.14),
                      foregroundColor: note.mood.accentColor,
                      icon: note.mood.icon,
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.surfaceAlt,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        note.tag,
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (showDate)
                      Text(
                        formatShortDayMonth(parseDateKey(note.dateKey)),
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                  ],
                ),
                if (note.title.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  Text(
                    note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: tokens.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  note.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: tokens.ink.withOpacity(0.88),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
