import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';
import 'stationery_widgets.dart';

class EventEditorSheet extends StatefulWidget {
  const EventEditorSheet({
    super.key,
    required this.store,
    this.existing,
    this.initialDate,
  });

  final AgendaStore store;
  final AgendaEvent? existing;
  final DateTime? initialDate;

  static Future<void> show(
    BuildContext context, {
    required AgendaStore store,
    AgendaEvent? event,
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => EventEditorSheet(
        store: store,
        existing: event,
        initialDate: initialDate,
      ),
    );
  }

  @override
  State<EventEditorSheet> createState() => _EventEditorSheetState();
}

class _EventEditorSheetState extends State<EventEditorSheet> {
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _descController = TextEditingController();

  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;
  late bool _isAllDay;
  late RecurrenceRule _recurrence;
  late int? _reminderMinutes;
  late String _calendarId;
  late int _colorValue;
  bool _saving = false;
  String? _errorText;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleController.text = existing.title;
      _locationController.text = existing.location;
      _descController.text = existing.description;
      _isAllDay = existing.isAllDay;
      _startDate = dateOnly(existing.startAt);
      _startTime = existing.isAllDay
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(existing.startAt);
      final endBase = existing.isAllDay
          ? existing.endAt.subtract(const Duration(days: 1))
          : existing.endAt;
      _endDate = dateOnly(endBase.isBefore(_startDate) ? _startDate : endBase);
      _endTime = existing.isAllDay
          ? const TimeOfDay(hour: 10, minute: 0)
          : TimeOfDay.fromDateTime(existing.endAt);
      _recurrence = RecurrenceRule.fromRrule(existing.rrule);
      _reminderMinutes = existing.reminderMinutes;
      _calendarId = existing.calendarId;
      _colorValue = existing.colorValue;
    } else {
      final base = dateOnly(widget.initialDate ?? DateTime.now());
      final nextHour = (DateTime.now().hour + 1).clamp(8, 22);
      _startDate = base;
      _endDate = base;
      _startTime = TimeOfDay(hour: nextHour, minute: 0);
      _endTime = TimeOfDay(hour: (nextHour + 1).clamp(0, 23), minute: 0);
      _isAllDay = false;
      _recurrence = RecurrenceRule.none;
      _reminderMinutes = 10;

      final defaultCal = widget.store.defaultWriteCalendar;
      _calendarId = defaultCal?.id ?? kLocalCalendarId;
      _colorValue = defaultCal?.colorValue ?? kEventColorPalette.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descController.dispose();
    super.dispose();
  }

  bool get _isReadOnlyCalendar {
    if (_calendarId == kLocalCalendarId) return false;
    final cal = widget.store.calendarById(_calendarId);
    return cal != null && !cal.isWritable;
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      _startDate = dateOnly(picked);
      if (_endDate.isBefore(_startDate)) {
        _endDate = _startDate;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _endDate = dateOnly(picked));
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked == null) return;
    setState(() {
      _startTime = picked;
      final startDt = _combine(_startDate, _startTime);
      final endDt = _combine(_endDate, _endTime);
      if (!endDt.isAfter(startDt)) {
        final adjusted = startDt.add(const Duration(hours: 1));
        _endDate = dateOnly(adjusted);
        _endTime = TimeOfDay.fromDateTime(adjusted);
      }
    });
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked == null) return;
    setState(() => _endTime = picked);
  }

  DateTime _combine(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Judul jadwal wajib diisi.');
      return;
    }

    final startAt = _isAllDay ? _startDate : _combine(_startDate, _startTime);
    final endAt = _isAllDay
        ? _endDate.add(const Duration(days: 1))
        : _combine(_endDate, _endTime);

    if (!_isAllDay && !endAt.isAfter(startAt)) {
      setState(
        () => _errorText = 'Waktu selesai harus setelah waktu mulai.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final saved = await widget.store.saveEvent(
        existing: widget.existing,
        calendarId: _calendarId,
        title: title,
        description: _descController.text,
        location: _locationController.text,
        startAt: startAt,
        endAt: endAt,
        isAllDay: _isAllDay,
        rrule: _recurrence.rrule,
        colorValue: _colorValue,
        reminderMinutes: _reminderMinutes,
      );
      if (!mounted) return;
      HapticFeedback.lightImpact();
      Navigator.of(context).pop();
      final msg = switch (saved.syncStatus) {
        EventSyncStatus.synced => 'Jadwal tersimpan & sinkron ke Google Calendar.',
        EventSyncStatus.pendingCreate ||
        EventSyncStatus.pendingUpdate =>
          'Jadwal tersimpan lokal (menunggu sync ke Google Calendar).',
        EventSyncStatus.localOnly => 'Jadwal lokal tersimpan.',
        EventSyncStatus.pendingDelete => 'Jadwal diperbarui.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      setState(() {
        _saving = false;
        _errorText = 'Gagal menyimpan jadwal: $e';
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await confirmDeleteDialog(
      context,
      title: 'Hapus Jadwal?',
      message: existing.isRecurring
          ? 'Menghapus jadwal berulang ini akan menghapus seluruh serinya dari kalender.'
          : 'Jadwal "${existing.title}" akan dihapus${existing.isLocal ? '.' : ' dan ikut disinkronkan ke Google Calendar.'}',
    );
    if (!confirmed || !mounted) return;
    await widget.store.deleteEvent(existing);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Jadwal dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final writableCalendars = widget.store.writableCalendars;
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
                title: _isEditing ? 'Edit Jadwal' : 'Jadwal Baru',
                trailing: _isEditing && !_isReadOnlyCalendar
                    ? IconButton(
                        onPressed: _delete,
                        tooltip: 'Hapus jadwal',
                        icon: Icon(Icons.delete_outline_rounded,
                            color: tokens.danger),
                      )
                    : null,
              ),
              if (_isEditing && widget.existing!.isRecurring) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tokens.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.repeat_rounded,
                          size: 16, color: tokens.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Jadwal berulang: perubahan akan berlaku untuk seluruh seri.',
                          style: textTheme.labelSmall?.copyWith(
                            color: tokens.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_isReadOnlyCalendar) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tokens.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Kalender ini bersifat hanya-baca (misal Hari Libur). Ubah tujuan ke kalender lain untuk menyalin atau mengedit.',
                    style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                enabled: !_isReadOnlyCalendar,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Judul Jadwal',
                  hintText: 'Contoh: Kuliah Pemrograman, Rapat Organisasi',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 12),

              // Calendar Target Selector
              if (!_isReadOnlyCalendar) ...[
                Text(
                  'Simpan ke Kalender',
                  style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
                ),
                const SizedBox(height: 7),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...writableCalendars.map((cal) {
                        final selected = _calendarId == cal.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: selected,
                            showCheckmark: false,
                            avatar: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: cal.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            label: Text(cal.name),
                            selectedColor: cal.color.withOpacity(0.18),
                            side: BorderSide(
                              color: selected ? cal.color : tokens.border,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _calendarId = cal.id;
                                _colorValue = cal.colorValue;
                              });
                            },
                          ),
                        );
                      }),
                      ChoiceChip(
                        selected: _calendarId == kLocalCalendarId,
                        showCheckmark: false,
                        avatar: Icon(
                          Icons.smartphone_rounded,
                          size: 14,
                          color: tokens.inkMuted,
                        ),
                        label: const Text('Lokal saja'),
                        selectedColor: tokens.accentSoft,
                        side: BorderSide(
                          color: _calendarId == kLocalCalendarId
                              ? tokens.accent
                              : tokens.border,
                        ),
                        onSelected: (_) =>
                            setState(() => _calendarId = kLocalCalendarId),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              SwitchListTile.adaptive(
                value: _isAllDay,
                onChanged: _isReadOnlyCalendar
                    ? null
                    : (val) => setState(() => _isAllDay = val),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Seharian (All-day)',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              // Date & Time Row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isReadOnlyCalendar ? null : _pickStartDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(formatShortDate(_startDate)),
                    ),
                  ),
                  if (!_isAllDay) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _isReadOnlyCalendar ? null : _pickStartTime,
                      icon: const Icon(Icons.access_time_rounded, size: 16),
                      label: Text(_startTime.format(context)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isReadOnlyCalendar ? null : _pickEndDate,
                      icon: const Icon(Icons.event_outlined, size: 16),
                      label: Text('Selesai: ${formatShortDayMonth(_endDate)}'),
                    ),
                  ),
                  if (!_isAllDay) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _isReadOnlyCalendar ? null : _pickEndTime,
                      icon: const Icon(Icons.schedule_rounded, size: 16),
                      label: Text(_endTime.format(context)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _locationController,
                enabled: !_isReadOnlyCalendar,
                decoration: const InputDecoration(
                  labelText: 'Lokasi (opsional)',
                  prefixIcon: Icon(Icons.place_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descController,
                enabled: !_isReadOnlyCalendar,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Catatan / Deskripsi (opsional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),

              // Recurrence
              Text(
                'Pengulangan',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: RecurrenceRule.values.map((rule) {
                  return ChoiceChip(
                    label: Text(rule.label),
                    selected: _recurrence == rule,
                    onSelected: _isReadOnlyCalendar
                        ? null
                        : (_) => setState(() => _recurrence = rule),
                    selectedColor: tokens.accentSoft,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Reminder
              Text(
                'Pengingat',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: kReminderOptions.map((opt) {
                  return ChoiceChip(
                    label: Text(opt.label),
                    selected: _reminderMinutes == opt.minutes,
                    onSelected: _isReadOnlyCalendar
                        ? null
                        : (_) => setState(() => _reminderMinutes = opt.minutes),
                    selectedColor: tokens.accentSoft,
                  );
                }).toList(),
              ),

              if (_calendarId == kLocalCalendarId) ...[
                const SizedBox(height: 12),
                Text(
                  'Warna Label',
                  style:
                      textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
                ),
                const SizedBox(height: 8),
                Row(
                  children: kEventColorPalette.map((colorVal) {
                    final selected = _colorValue == colorVal;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        onTap: () => setState(() => _colorValue = colorVal),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Color(colorVal),
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(color: tokens.ink, width: 2.5)
                                : null,
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              if (!_isReadOnlyCalendar) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _isEditing ? 'Simpan Perubahan' : 'Simpan Jadwal',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
