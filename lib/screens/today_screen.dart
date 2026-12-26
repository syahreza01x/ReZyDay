import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/persona_date_header.dart';
import '../widgets/persona_motifs.dart';
import '../widgets/stationery_widgets.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.store,
    required this.selectedDate,
    required this.onSelectDate,
    required this.onToggleTheme,
    required this.onOpenSync,
    required this.onOpenEventEditor,
    required this.onOpenTaskEditor,
    required this.onOpenNoteEditor,
  });

  final AgendaStore store;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenSync;
  final void Function({AgendaEvent? event, DateTime? initialDate})
      onOpenEventEditor;
  final void Function({TaskItem? task, DateTime? initialDate}) onOpenTaskEditor;
  final void Function({DailyNote? note, DateTime? initialDate})
      onOpenNoteEditor;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Future<void> _handleRefresh() async {
    final err = await widget.store.syncCalendarsAndEvents(
      anchor: widget.selectedDate,
    );
    if (!mounted || err == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isP5 = tokens.preset == PersonaThemePreset.shibuya;

    final now = DateTime.now();
    final today = dateOnly(now);
    final selected = dateOnly(widget.selectedDate);
    final isViewingToday = isSameDay(selected, today);

    final events = store.eventsOnDate(selected);
    final tasks = store.tasksOnDate(selected);
    final overdue = isViewingToday ? store.overdueTasks(referenceDay: today) : const <TaskItem>[];
    final notes = store.notesOnDate(selected);

    final doneCount = tasks.where((t) => t.isCompleted).length;
    final progress = tasks.isEmpty ? 0.0 : doneCount / tasks.length;

    // 7-day strip anchored around selected date when far from today, otherwise around today.
    final dayDiff = selected.difference(today).inDays;
    final stripStart = dayDiff.abs() <= 3
        ? today.subtract(const Duration(days: 2))
        : selected.subtract(const Duration(days: 3));
    final stripDays = List.generate(7, (i) => stripStart.add(Duration(days: i)));

    return RefreshIndicator(
      onRefresh: _handleRefresh,
      color: tokens.accent,
      backgroundColor: tokens.surface,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
        children: [
          PersonaDateHeader(
            now: now,
            preset: store.themePreset,
            onTogglePreset: widget.onToggleTheme,
            onOpenSync: widget.onOpenSync,
            isSyncing: store.isSyncing,
            syncConnected: store.calendarPermissionGranted,
            pendingSyncCount: store.pendingSyncCount,
          ),
          const SizedBox(height: 16),

          // Hero Agenda Summary Card
          StationerySurface(
            showPersonaRibbon: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isP5)
                      const PhantomMaskBadge()
                    else
                      const SeesArmbandBadge(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isViewingToday
                            ? 'AGENDA HARI INI'
                            : formatShortDate(selected).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: tokens.inkMuted,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    if (!isViewingToday)
                      OutlinedButton.icon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          widget.onSelectDate(today);
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: tokens.surface.withOpacity(0.94),
                          foregroundColor: tokens.accent,
                          side: BorderSide(
                            color: tokens.accent.withOpacity(0.45),
                            width: 1.2,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          Icons.today_rounded,
                          size: 14,
                          color: tokens.accent,
                        ),
                        label: Text(
                          'Kembali',
                          style: textTheme.labelSmall?.copyWith(
                            color: tokens.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${weekdayTitleOf(selected)}, ${selected.day} ${monthShortOf(selected)}',
                  style: textTheme.headlineMedium?.copyWith(
                    color: tokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _HeroMetricPill(
                      icon: Icons.event_outlined,
                      label: 'Jadwal',
                      value: '${events.length}',
                      color: tokens.accent,
                      bgColor: tokens.accentSoft,
                    ),
                    const SizedBox(width: 8),
                    _HeroMetricPill(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Tugas',
                      value: tasks.isEmpty ? '0' : '$doneCount/${tasks.length}',
                      color: tokens.positive,
                      bgColor: tokens.positiveSoft,
                    ),
                    const SizedBox(width: 8),
                    _HeroMetricPill(
                      icon: Icons.edit_note_rounded,
                      label: 'Catatan',
                      value: '${notes.length}',
                      color: tokens.ink,
                      bgColor: tokens.surfaceAlt,
                    ),
                  ],
                ),
                if (tasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: tokens.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.positive),
                    ),
                  ),
                ],
                if (store.isCalendarSupported &&
                    !store.calendarPermissionGranted) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: widget.onOpenSync,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.accentSoft.withOpacity(0.75),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tokens.accent.withOpacity(0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.sync_rounded,
                            size: 18,
                            color: tokens.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Hubungkan Google Calendar untuk baca & tulis jadwal otomatis.',
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: tokens.accent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else if (store.pendingSyncCount > 0) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _handleRefresh,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.cloud_upload_outlined,
                            size: 16,
                            color: tokens.warning,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '${store.pendingSyncCount} perubahan menunggu sync — ketuk untuk sinkron.',
                              style: textTheme.labelSmall?.copyWith(
                                color: tokens.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 7-day horizontal date selector
          Row(
            children: stripDays.map((day) {
              final isSelected = isSameDay(day, selected);
              final isToday = isSameDay(day, today);
              final dotColors = store.eventDotColorsOnDate(day);
              final hasTask = store.hasOpenTaskOnDate(day);
              final hasNote = store.hasNoteOnDate(day);

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Semantics(
                    button: true,
                    selected: isSelected,
                    label: formatDayFull(day),
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onSelectDate(day);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? tokens.accent
                              : (isToday
                                  ? tokens.accentSoft.withOpacity(0.85)
                                  : tokens.surface.withOpacity(0.75)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? tokens.accent
                                : (isToday
                                    ? tokens.accent.withOpacity(0.55)
                                    : tokens.border),
                            width: isSelected || isToday ? 1.3 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              weekdayShortOf(day),
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: isSelected
                                    ? tokens.onAccent.withOpacity(0.88)
                                    : tokens.inkMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${day.day}',
                              style: textTheme.titleMedium?.copyWith(
                                color:
                                    isSelected ? tokens.onAccent : tokens.ink,
                                fontWeight: FontWeight.w800,
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 6,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (dotColors.isNotEmpty)
                                    ...dotColors.take(2).map(
                                          (c) => Container(
                                            width: 4.5,
                                            height: 4.5,
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? tokens.onAccent
                                                  : Color(c),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                  if (hasTask)
                                    Container(
                                      width: 4.5,
                                      height: 4.5,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? tokens.onAccent
                                            : tokens.positive,
                                        shape: BoxShape.rectangle,
                                        borderRadius: BorderRadius.circular(1),
                                      ),
                                    ),
                                  if (hasNote && dotColors.length < 2)
                                    Container(
                                      width: 4.5,
                                      height: 4.5,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? tokens.onAccent
                                            : tokens.warning,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // Section: Schedule / Events
          PersonaSectionHeading(
            title: isViewingToday
                ? 'Jadwal Hari Ini'
                : 'Jadwal · ${formatShortDayMonth(selected)}',
            trailing: TextButton.icon(
              onPressed: () =>
                  widget.onOpenEventEditor(initialDate: selected),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Jadwal'),
            ),
          ),
          const SizedBox(height: 6),
          if (events.isEmpty)
            StationerySurface(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: StationeryEmptyState(
                kind: EmptyArtKind.schedule,
                title: 'Belum ada jadwal',
                message:
                    'Tanggal ini masih kosong. Tambah jadwal baru atau sinkronkan Google Calendar.',
                actionLabel: 'Tambah Jadwal',
                onAction: () =>
                    widget.onOpenEventEditor(initialDate: selected),
              ),
            )
          else
            ...events.map((ev) {
              return EventAgendaTile(
                event: ev,
                calendarName: store.eventCalendarBadge(ev),
                onTap: () => widget.onOpenEventEditor(event: ev),
              );
            }),

          // Section: Overdue Tasks (only on Today view)
          if (overdue.isNotEmpty) ...[
            const SizedBox(height: 18),
            PersonaSectionHeading(
              title: 'Tertunda (${overdue.length})',
              trailing: PersonaStamp(
                label: 'Lewat tenggat',
                backgroundColor: tokens.dangerSoft,
                foregroundColor: tokens.danger,
              ),
            ),
            const SizedBox(height: 8),
            ...overdue.map(
              (task) => TaskCheckTile(
                task: task,
                referenceDay: today,
                onToggle: () {
                  HapticFeedback.selectionClick();
                  store.toggleTaskCompleted(task);
                },
                onTap: () => widget.onOpenTaskEditor(task: task),
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Section: Tasks for selected day
          PersonaSectionHeading(
            title: isViewingToday
                ? 'Tugas Hari Ini'
                : 'Tugas · ${formatShortDayMonth(selected)}',
            trailing: TextButton.icon(
              onPressed: () =>
                  widget.onOpenTaskEditor(initialDate: selected),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Tugas'),
            ),
          ),
          const SizedBox(height: 6),
          if (tasks.isEmpty)
            StationerySurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.task_alt_rounded,
                    color: tokens.inkMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Belum ada tugas untuk tanggal ini.',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        widget.onOpenTaskEditor(initialDate: selected),
                    child: const Text('Buat'),
                  ),
                ],
              ),
            )
          else
            ...tasks.map(
              (task) => TaskCheckTile(
                task: task,
                referenceDay: today,
                onToggle: () {
                  HapticFeedback.selectionClick();
                  store.toggleTaskCompleted(task);
                },
                onTap: () => widget.onOpenTaskEditor(task: task),
              ),
            ),

          const SizedBox(height: 18),

          // Section: Daily Notes
          PersonaSectionHeading(
            title: isViewingToday
                ? 'Catatan Harian'
                : 'Catatan · ${formatShortDayMonth(selected)}',
            trailing: TextButton.icon(
              onPressed: () =>
                  widget.onOpenNoteEditor(initialDate: selected),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Tulis'),
            ),
          ),
          const SizedBox(height: 6),
          if (notes.isEmpty)
            StationerySurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    color: tokens.inkMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Catat momen, ide, atau refleksi singkat hari ini.',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        widget.onOpenNoteEditor(initialDate: selected),
                    child: const Text('Tulis'),
                  ),
                ],
              ),
            )
          else
            ...notes.map(
              (note) => DailyNoteCard(
                note: note,
                onTap: () => widget.onOpenNoteEditor(note: note),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroMetricPill extends StatelessWidget {
  const _HeroMetricPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 13.5, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
