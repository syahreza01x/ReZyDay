import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';

enum QuickAddChoice { event, task, note }

class QuickAddSheet extends StatelessWidget {
  const QuickAddSheet({super.key, required this.selectedDate});

  final DateTime selectedDate;

  static Future<QuickAddChoice?> show(
    BuildContext context, {
    required DateTime selectedDate,
  }) {
    return showModalBottomSheet<QuickAddChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => QuickAddSheet(selectedDate: selectedDate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PersonaSectionHeading(
              title: 'Tambah Cepat',
              trailing: Text(
                formatShortDayMonth(selectedDate),
                style: textTheme.labelSmall?.copyWith(
                  color: tokens.inkMuted,
                  fontFeatures: kTabularFigures,
                ),
              ),
            ),
            const SizedBox(height: 14),
            _QuickAddOptionTile(
              icon: Icons.event_available_rounded,
              color: tokens.accent,
              bgColor: tokens.accentSoft,
              title: 'Jadwal Baru',
              subtitle: 'Sinkron dua arah ke Google Calendar atau lokal',
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(QuickAddChoice.event);
              },
            ),
            const SizedBox(height: 10),
            _QuickAddOptionTile(
              icon: Icons.check_circle_outline_rounded,
              color: tokens.positive,
              bgColor: tokens.positiveSoft,
              title: 'Tugas Harian',
              subtitle: 'Checklist dengan prioritas, tenggat, dan pengingat',
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(QuickAddChoice.task);
              },
            ),
            const SizedBox(height: 10),
            _QuickAddOptionTile(
              icon: Icons.edit_note_rounded,
              color: tokens.warning,
              bgColor: tokens.warningSoft,
              title: 'Catatan Harian',
              subtitle: 'Tulis jurnal, ide, atau refleksi dengan stamp mood',
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(QuickAddChoice.note);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddOptionTile extends StatelessWidget {
  const _QuickAddOptionTile({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color bgColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.border, width: 1.15),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
