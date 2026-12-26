import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';
import 'stationery_widgets.dart';

class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({
    super.key,
    required this.store,
    this.existing,
    this.initialDate,
  });

  final AgendaStore store;
  final TaskItem? existing;
  final DateTime? initialDate;

  static Future<void> show(
    BuildContext context, {
    required AgendaStore store,
    TaskItem? task,
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TaskEditorSheet(
        store: store,
        existing: task,
        initialDate: initialDate,
      ),
    );
  }

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  TaskPriority _priority = TaskPriority.medium;
  int? _reminderMinutes;
  String? _errorText;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleController.text = existing.title;
      _notesController.text = existing.notes;
      _dueDate =
          existing.dueDateKey != null ? parseDateKey(existing.dueDateKey!) : null;
      _dueTime = existing.dueMinutes != null
          ? TimeOfDay(
              hour: existing.dueMinutes! ~/ 60,
              minute: existing.dueMinutes! % 60,
            )
          : null;
      _priority = existing.priority;
      _reminderMinutes = existing.reminderMinutes;
    } else {
      _dueDate = dateOnly(widget.initialDate ?? DateTime.now());
      _priority = TaskPriority.medium;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _dueDate = dateOnly(picked));
  }

  Future<void> _pickDueTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null) return;
    setState(() {
      _dueDate ??= dateOnly(DateTime.now());
      _dueTime = picked;
    });
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Judul tugas wajib diisi.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final dueKey = _dueDate != null ? dateKeyFrom(_dueDate!) : null;
    final dueMins =
        _dueTime != null ? _dueTime!.hour * 60 + _dueTime!.minute : null;

    if (widget.existing == null) {
      await widget.store.addTask(
        title: title,
        notes: _notesController.text,
        dueDateKey: dueKey,
        dueMinutes: dueMins,
        priority: _priority,
        reminderMinutes: _reminderMinutes,
      );
    } else {
      await widget.store.updateTask(
        widget.existing!.copyWith(
          title: title,
          notes: _notesController.text.trim(),
          dueDateKey: dueKey,
          clearDueDate: dueKey == null,
          dueMinutes: dueMins,
          clearDueMinutes: dueMins == null,
          priority: _priority,
          reminderMinutes: _reminderMinutes,
          clearReminder: _reminderMinutes == null,
        ),
      );
    }

    if (!mounted) return;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await confirmDeleteDialog(
      context,
      title: 'Hapus Tugas?',
      message: 'Tugas "${existing.title}" akan dihapus dari daftar.',
    );
    if (!confirmed || !mounted) return;
    await widget.store.deleteTask(existing);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
              PersonaSectionHeading(
                title: _isEditing ? 'Edit Tugas' : 'Tugas Baru',
                trailing: _isEditing
                    ? IconButton(
                        onPressed: _delete,
                        tooltip: 'Hapus tugas',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: tokens.danger,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                autofocus: !_isEditing,
                decoration: InputDecoration(
                  labelText: 'Nama Tugas',
                  hintText: 'Contoh: Kumpulkan laporan praktikum',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesController,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Prioritas',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: TaskPriority.values.map((p) {
                  final color = switch (p) {
                    TaskPriority.high => tokens.danger,
                    TaskPriority.medium => tokens.accent,
                    TaskPriority.low => tokens.inkMuted,
                  };
                  return ChoiceChip(
                    label: Text(p.label),
                    selected: _priority == p,
                    selectedColor: color.withOpacity(0.18),
                    side: BorderSide(
                      color: _priority == p ? color : tokens.border,
                    ),
                    onSelected: (_) => setState(() => _priority = p),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'Tenggat Waktu',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDueDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(
                        _dueDate == null
                            ? 'Tanpa tanggal'
                            : formatShortDate(_dueDate!),
                      ),
                    ),
                  ),
                  if (_dueDate != null)
                    IconButton(
                      onPressed: () => setState(() {
                        _dueDate = null;
                        _dueTime = null;
                      }),
                      tooltip: 'Hapus tanggal',
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  const SizedBox(width: 4),
                  OutlinedButton.icon(
                    onPressed: _pickDueTime,
                    icon: const Icon(Icons.access_time_rounded, size: 16),
                    label: Text(
                      _dueTime == null ? 'Jam' : _dueTime!.format(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Pengingat Lokal',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kReminderOptions.take(5).map((opt) {
                  return ChoiceChip(
                    label: Text(opt.label),
                    selected: _reminderMinutes == opt.minutes,
                    selectedColor: tokens.accentSoft,
                    onSelected: (_) =>
                        setState(() => _reminderMinutes = opt.minutes),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEditing ? 'Simpan Tugas' : 'Tambah Tugas'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
