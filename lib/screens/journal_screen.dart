import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/persona_motifs.dart';
import '../widgets/stationery_widgets.dart';

enum JournalSegment { notes, tasks }

class JournalScreen extends StatefulWidget {
  const JournalScreen({
    super.key,
    required this.store,
    required this.onOpenTaskEditor,
    required this.onOpenNoteEditor,
  });

  final AgendaStore store;
  final void Function({TaskItem? task, DateTime? initialDate}) onOpenTaskEditor;
  final void Function({DailyNote? note, DateTime? initialDate})
      onOpenNoteEditor;

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  JournalSegment _segment = JournalSegment.notes;
  final TextEditingController _searchController = TextEditingController();
  NoteMood? _selectedMood;
  String? _selectedTag;
  bool _showCompletedTasks = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 108),
      children: [
        PersonaSectionHeading(
          title: 'Catatan & Tugas',
          trailing: PersonaStamp(
            label: _segment == JournalSegment.notes
                ? '${store.notes.length} Catatan'
                : '${store.tasks.where((t) => !t.isCompleted).length} Aktif',
            backgroundColor: tokens.accentSoft,
            foregroundColor: tokens.accent,
          ),
        ),
        const SizedBox(height: 12),

        // Segmented switcher
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: [
              _SegmentButton(
                label: 'Catatan Harian',
                icon: Icons.menu_book_rounded,
                selected: _segment == JournalSegment.notes,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _segment = JournalSegment.notes);
                },
              ),
              _SegmentButton(
                label: 'Semua Tugas',
                icon: Icons.checklist_rounded,
                selected: _segment == JournalSegment.tasks,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _segment = JournalSegment.tasks);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_segment == JournalSegment.notes) ...[
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari catatan, judul, atau tag...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded, size: 19),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Semua'),
                  selected: _selectedMood == null,
                  onSelected: (_) => setState(() => _selectedMood = null),
                  backgroundColor: tokens.surface,
                  selectedColor: tokens.accentSoft,
                ),
                const SizedBox(width: 6),
                ...NoteMood.values.map((mood) {
                  final active = _selectedMood == mood;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      showCheckmark: false,
                      avatar: Icon(mood.icon, size: 16, color: mood.accentColor),
                      label: Text(mood.label),
                      selected: active,
                      backgroundColor: tokens.surface,
                      selectedColor: mood.accentColor.withOpacity(0.18),
                      side: BorderSide(
                        color: active
                            ? mood.accentColor.withOpacity(0.65)
                            : tokens.border,
                      ),
                      onSelected: (_) => setState(
                        () => _selectedMood = active ? null : mood,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Semua Tag'),
                  selected: _selectedTag == null,
                  onSelected: (_) => setState(() => _selectedTag = null),
                  backgroundColor: tokens.surface,
                  selectedColor: tokens.accentSoft,
                ),
                const SizedBox(width: 6),
                ...kQuickNoteTags.map((tag) {
                  final active = _selectedTag == tag;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      showCheckmark: false,
                      label: Text(tag),
                      selected: active,
                      backgroundColor: tokens.surface,
                      selectedColor: tokens.accentSoft,
                      side: BorderSide(
                        color: active ? tokens.accent : tokens.border,
                      ),
                      onSelected: (_) => setState(
                        () => _selectedTag = active ? null : tag,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Builder(
            builder: (context) {
              final results = store.searchNotes(
                _searchController.text,
                mood: _selectedMood,
                tag: _selectedTag,
              );
              final hasFilter = _searchController.text.isNotEmpty ||
                  _selectedMood != null ||
                  _selectedTag != null;
              if (results.isEmpty) {
                return StationerySurface(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: StationeryEmptyState(
                    kind: EmptyArtKind.notes,
                    title: !hasFilter
                        ? 'Belum ada catatan harian'
                        : 'Catatan tidak ditemukan',
                    message: !hasFilter
                        ? 'Abadikan jurnal harian, game yang dimainkan, atau aktivitas hari ini.'
                        : 'Coba ubah kata kunci pencarian atau filter mood/tag.',
                    actionLabel: 'Tulis Catatan',
                    onAction: () =>
                        widget.onOpenNoteEditor(initialDate: DateTime.now()),
                  ),
                );
              }
              return Column(
                children: results
                    .map(
                      (note) => DailyNoteCard(
                        note: note,
                        showDate: true,
                        onTap: () => widget.onOpenNoteEditor(note: note),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ] else ...[
          Builder(
            builder: (context) {
              final today = dateOnly(DateTime.now());
              final todayKey = dateKeyFrom(today);
              final allTasks = store.tasks;

              if (allTasks.isEmpty) {
                return StationerySurface(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: StationeryEmptyState(
                    kind: EmptyArtKind.tasks,
                    title: 'Daftar tugas masih bersih',
                    message:
                        'Tambah checklist harian dengan prioritas & pengingat lokal.',
                    actionLabel: 'Tambah Tugas',
                    onAction: () =>
                        widget.onOpenTaskEditor(initialDate: DateTime.now()),
                  ),
                );
              }

              final overdue = allTasks
                  .where((t) => t.isOverdueOn(today))
                  .toList();
              final todayTasks = allTasks
                  .where((t) => !t.isCompleted && t.dueDateKey == todayKey)
                  .toList();
              final upcoming = allTasks
                  .where((t) =>
                      !t.isCompleted &&
                      t.dueDateKey != null &&
                      t.dueDateKey!.compareTo(todayKey) > 0)
                  .toList();
              final unscheduled = allTasks
                  .where((t) =>
                      !t.isCompleted &&
                      (t.dueDateKey == null || t.dueDateKey!.isEmpty))
                  .toList();
              final completed = allTasks.where((t) => t.isCompleted).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (overdue.isNotEmpty) ...[
                    _TaskGroupHeader(
                      label: 'Terlambat (${overdue.length})',
                      color: tokens.danger,
                    ),
                    ...overdue.map((t) => _buildTaskTile(t, today)),
                    const SizedBox(height: 12),
                  ],
                  if (todayTasks.isNotEmpty) ...[
                    _TaskGroupHeader(
                      label: 'Hari Ini (${todayTasks.length})',
                      color: tokens.accent,
                    ),
                    ...todayTasks.map((t) => _buildTaskTile(t, today)),
                    const SizedBox(height: 12),
                  ],
                  if (upcoming.isNotEmpty) ...[
                    _TaskGroupHeader(
                      label: 'Mendatang (${upcoming.length})',
                      color: tokens.ink,
                    ),
                    ...upcoming.map((t) => _buildTaskTile(t, today)),
                    const SizedBox(height: 12),
                  ],
                  if (unscheduled.isNotEmpty) ...[
                    _TaskGroupHeader(
                      label: 'Tanpa Tanggal (${unscheduled.length})',
                      color: tokens.inkMuted,
                    ),
                    ...unscheduled.map((t) => _buildTaskTile(t, today)),
                    const SizedBox(height: 12),
                  ],
                  if (completed.isNotEmpty) ...[
                    InkWell(
                      onTap: () => setState(
                        () => _showCompletedTasks = !_showCompletedTasks,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Text(
                              'Selesai (${completed.length})',
                              style: textTheme.labelLarge?.copyWith(
                                color: tokens.positive,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showCompletedTasks
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: tokens.positive,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_showCompletedTasks)
                      ...completed.map((t) => _buildTaskTile(t, today)),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildTaskTile(TaskItem task, DateTime today) {
    return TaskCheckTile(
      task: task,
      referenceDay: today,
      onToggle: () {
        HapticFeedback.selectionClick();
        widget.store.toggleTaskCompleted(task);
      },
      onTap: () => widget.onOpenTaskEditor(task: task),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? tokens.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: selected ? Border.all(color: tokens.border) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? tokens.accent : tokens.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? tokens.ink : tokens.inkMuted,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskGroupHeader extends StatelessWidget {
  const _TaskGroupHeader({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
