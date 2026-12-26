import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/persona_motifs.dart';
import '../widgets/stationery_widgets.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.store,
    required this.selectedDate,
    required this.onSelectDate,
    required this.onOpenSync,
    required this.onOpenEventEditor,
    required this.onOpenTaskEditor,
    required this.onOpenNoteEditor,
  });

  final AgendaStore store;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onOpenSync;
  final void Function({AgendaEvent? event, DateTime? initialDate})
      onOpenEventEditor;
  final void Function({TaskItem? task, DateTime? initialDate}) onOpenTaskEditor;
  final void Function({DailyNote? note, DateTime? initialDate})
      onOpenNoteEditor;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _visibleMonth = DateTime(widget.selectedDate.year, widget.selectedDate.month);
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      _visibleMonth = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
      );
    }
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
  }

  void _jumpToday() {
    final today = dateOnly(DateTime.now());
    HapticFeedback.selectionClick();
    setState(() {
      _visibleMonth = DateTime(today.year, today.month);
    });
    widget.onSelectDate(today);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final today = dateOnly(DateTime.now());
    final selected = dateOnly(widget.selectedDate);

    final firstOfMonth = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 1 -> 0 blanks
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final events = store.eventsOnDate(selected);
    final tasks = store.tasksOnDate(selected);
    final notes = store.notesOnDate(selected);

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
      children: [
        // Top Month Navigation Bar
        Row(
          children: [
            Expanded(
              child: Text(
                formatMonthYear(_visibleMonth),
                style: textTheme.headlineMedium?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              onPressed: () => _shiftMonth(-1),
              tooltip: 'Bulan sebelumnya',
              icon: Icon(Icons.chevron_left_rounded, color: tokens.ink),
            ),
            IconButton(
              onPressed: () => _shiftMonth(1),
              tooltip: 'Bulan berikutnya',
              icon: Icon(Icons.chevron_right_rounded, color: tokens.ink),
            ),
            OutlinedButton(
              onPressed: _jumpToday,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Hari Ini',
                style: textTheme.labelSmall?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Interactive Monthly Calendar Grid
        StationerySurface(
          showPersonaRibbon: true,
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
          child: Column(
            children: [
              Row(
                children: List.generate(7, (idx) {
                  final isWeekend = idx >= 5;
                  return Expanded(
                    child: Center(
                      child: Text(
                        weekdayShortIndex(idx),
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: isWeekend ? tokens.danger : tokens.inkMuted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 2,
                  childAspectRatio: 0.92,
                ),
                itemBuilder: (context, index) {
                  final dayNum = index - leadingBlanks + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final cellDate = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    dayNum,
                  );
                  final isSelected = isSameDay(cellDate, selected);
                  final isToday = isSameDay(cellDate, today);
                  final isWeekend = cellDate.weekday >= 6;
                  final dotColors = store.eventDotColorsOnDate(cellDate);
                  final hasTask = store.hasOpenTaskOnDate(cellDate);
                  final hasNote = store.hasNoteOnDate(cellDate);

                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: formatDayFull(cellDate),
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onSelectDate(cellDate);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? tokens.accent
                              : (isToday
                                  ? tokens.accentSoft
                                  : Colors.transparent),
                          borderRadius: BorderRadius.circular(10),
                          border: isToday && !isSelected
                              ? Border.all(
                                  color: tokens.accent.withOpacity(0.75),
                                  width: 1.2,
                                )
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: textTheme.bodyMedium?.copyWith(
                                color: isSelected
                                    ? tokens.onAccent
                                    : (isWeekend ? tokens.danger : tokens.ink),
                                fontWeight: isSelected || isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                            const SizedBox(height: 3),
                            SizedBox(
                              height: 6,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ...dotColors.take(3).map(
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
                                  if (hasTask && dotColors.length < 3)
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
                  );
                },
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendDot(color: tokens.accent, label: 'Jadwal'),
                  const SizedBox(width: 12),
                  _LegendDot(
                    color: tokens.positive,
                    label: 'Tugas',
                    square: true,
                  ),
                  const SizedBox(width: 12),
                  _LegendDot(color: tokens.warning, label: 'Catatan'),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Show filter chips only when there are multiple sub-calendars or sync is not yet active.
        if (!store.calendarPermissionGranted || store.calendars.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: Icon(
                    store.calendarPermissionGranted
                        ? Icons.sync_rounded
                        : Icons.add_link_rounded,
                    size: 16,
                    color: tokens.accent,
                  ),
                  label: Text(
                    store.calendarPermissionGranted
                        ? 'Atur Kalender'
                        : 'Hubungkan Google',
                  ),
                  onPressed: widget.onOpenSync,
                  backgroundColor: tokens.surface,
                  side: BorderSide(color: tokens.border),
                ),
                const SizedBox(width: 8),
                ...store.calendars.map((cal) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: cal.isVisible,
                      showCheckmark: false,
                      avatar: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: cal.isVisible
                              ? cal.color
                              : tokens.inkMuted.withOpacity(0.4),
                          shape: BoxShape.circle,
                        ),
                      ),
                      label: Text(
                        cal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selectedColor: cal.color.withOpacity(0.14),
                      backgroundColor: tokens.surface,
                      side: BorderSide(
                        color: cal.isVisible
                            ? cal.color.withOpacity(0.6)
                            : tokens.border,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        store.toggleCalendarVisibility(cal.id);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else
          const SizedBox(height: 16),

        // Selected Date Agenda
        PersonaSectionHeading(
          title: formatDayFull(selected),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    widget.onOpenEventEditor(initialDate: selected),
                icon: const Icon(Icons.event_outlined, size: 16),
                label: const Text('Jadwal'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    widget.onOpenTaskEditor(initialDate: selected),
                icon: const Icon(Icons.check_box_outlined, size: 16),
                label: const Text('Tugas'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    widget.onOpenNoteEditor(initialDate: selected),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Catatan'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (events.isEmpty && tasks.isEmpty && notes.isEmpty)
          StationerySurface(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: StationeryEmptyState(
              kind: EmptyArtKind.schedule,
              title: 'Tanggal ini masih lengang',
              message:
                  'Belum ada jadwal, tugas, ataupun catatan di ${formatShortDate(selected)}.',
              actionLabel: 'Tambah Jadwal',
              onAction: () => widget.onOpenEventEditor(initialDate: selected),
            ),
          )
        else ...[
          ...events.map((ev) {
            return EventAgendaTile(
              event: ev,
              calendarName: store.eventCalendarBadge(ev),
              onTap: () => widget.onOpenEventEditor(event: ev),
            );
          }),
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
          ...notes.map(
            (note) => DailyNoteCard(
              note: note,
              onTap: () => widget.onOpenNoteEditor(note: note),
            ),
          ),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    this.square = false,
  });

  final Color color;
  final String label;
  final bool square;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: square ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: square ? BorderRadius.circular(1.5) : null,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 10.5),
        ),
      ],
    );
  }
}
