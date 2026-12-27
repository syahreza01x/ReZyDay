import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../models/agenda_models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';
import 'stationery_widgets.dart';

class NoteEditorSheet extends StatefulWidget {
  const NoteEditorSheet({
    super.key,
    required this.store,
    this.existing,
    this.initialDate,
  });

  final AgendaStore store;
  final DailyNote? existing;
  final DateTime? initialDate;

  static Future<void> show(
    BuildContext context, {
    required AgendaStore store,
    DailyNote? note,
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NoteEditorSheet(
        store: store,
        existing: note,
        initialDate: initialDate,
      ),
    );
  }

  @override
  State<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<NoteEditorSheet> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();

  late DateTime _date;
  late NoteMood _mood;
  late String _tag;
  String? _errorText;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleController.text = existing.title;
      _contentController.text = existing.content;
      _date = parseDateKey(existing.dateKey);
      _mood = existing.mood;
      _tag = existing.tag;
    } else {
      _date = dateOnly(widget.initialDate ?? DateTime.now());
      _mood = NoteMood.good;
      _tag = kQuickNoteTags.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _date = dateOnly(picked));
  }

  Future<void> _save() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      setState(() => _errorText = 'Isi catatan tidak boleh kosong.');
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });

    if (widget.existing == null) {
      await widget.store.addNote(
        dateKey: dateKeyFrom(_date),
        title: _titleController.text,
        content: content,
        mood: _mood,
        tag: _tag,
      );
    } else {
      await widget.store.updateNote(
        widget.existing!.copyWith(
          dateKey: dateKeyFrom(_date),
          title: _titleController.text.trim(),
          content: content,
          mood: _mood,
          tag: _tag,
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
      title: 'Hapus Catatan?',
      message: 'Catatan harian ini akan dihapus permanen.',
    );
    if (!confirmed || !mounted) return;
    await widget.store.deleteNote(existing.id);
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
                title: _isEditing ? 'Edit Catatan' : 'Catatan Harian',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 15),
                      label: Text(formatShortDayMonth(_date)),
                    ),
                    if (_isEditing)
                      IconButton(
                        onPressed: _delete,
                        tooltip: 'Hapus catatan',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: tokens.danger,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Text(
                'Mood Hari Ini',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: NoteMood.values.map((m) {
                  final active = _mood == m;
                  return ChoiceChip(
                    showCheckmark: false,
                    avatar: Icon(m.icon, size: 16, color: m.accentColor),
                    label: Text(m.label),
                    selected: active,
                    selectedColor: m.accentColor.withOpacity(0.18),
                    side: BorderSide(
                      color: active ? m.accentColor : tokens.border,
                    ),
                    onSelected: (_) => setState(() => _mood = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              Text(
                'Tag',
                style: textTheme.labelMedium?.copyWith(color: tokens.inkMuted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...kQuickNoteTags,
                  if (!kQuickNoteTags.contains(_tag) && _tag.isNotEmpty) _tag,
                ].map((tag) {
                  final active = _tag == tag;
                  return ChoiceChip(
                    label: Text(tag),
                    selected: active,
                    selectedColor: tokens.accentSoft,
                    onSelected: (_) => setState(() => _tag = tag),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Judul (opsional)',
                  hintText: 'Contoh: Progress proyek minggu ini',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contentController,
                minLines: 5,
                maxLines: 10,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Isi Catatan',
                  hintText: 'Tulis apa yang terjadi, ide, atau rencana esok...',
                  alignLabelWithHint: true,
                  errorText: _errorText,
                ),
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
                  label: Text(
                    _isEditing ? 'Simpan Perubahan' : 'Simpan Catatan',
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
