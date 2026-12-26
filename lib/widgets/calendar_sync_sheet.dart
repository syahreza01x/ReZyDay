import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'persona_motifs.dart';
import 'stationery_widgets.dart';

class CalendarSyncSheet extends StatelessWidget {
  const CalendarSyncSheet({super.key, required this.store});

  final AgendaStore store;

  static Future<void> show(
    BuildContext context, {
    required AgendaStore store,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CalendarSyncSheet(store: store),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final calendars = store.calendars;
        final isSupported = store.isCalendarSupported;
        final hasCalPerm = store.calendarPermissionGranted;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PersonaSectionHeading(
                    title: 'Google Calendar & Pengingat',
                    trailing: PersonaStamp(
                      label: hasCalPerm ? 'Aktif' : 'Belum Aktif',
                      backgroundColor:
                          hasCalPerm ? tokens.positiveSoft : tokens.surfaceAlt,
                      foregroundColor:
                          hasCalPerm ? tokens.positive : tokens.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 12),

                  StationerySurface(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              hasCalPerm
                                  ? Icons.cloud_done_outlined
                                  : Icons.sync_rounded,
                              color: hasCalPerm
                                  ? tokens.positive
                                  : tokens.accent,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    !isSupported
                                        ? 'Mode Pratinjau Desktop'
                                        : hasCalPerm
                                            ? 'Terhubung ke Kalender HP'
                                            : 'Sambungkan Akun Google',
                                    style: textTheme.titleMedium?.copyWith(
                                      color: tokens.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    !isSupported
                                        ? 'Sinkronisasi Google Calendar native aktif di Android.'
                                        : hasCalPerm
                                            ? '${formatSyncTimestamp(store.lastSyncAt)}${store.pendingSyncCount > 0 ? ' · ${store.pendingSyncCount} pending' : ''}'
                                            : 'Membaca & menulis langsung lewat akun Google yang sudah login di HP (tanpa setup OAuth).',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: tokens.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (store.lastSyncError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            store.lastSyncError!,
                            style: textTheme.bodySmall
                                ?.copyWith(color: tokens.danger),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: (!isSupported || store.isSyncing)
                                ? null
                                : () async {
                                    HapticFeedback.selectionClick();
                                    if (!hasCalPerm) {
                                      await store
                                          .requestCalendarPermissionAndSync();
                                    } else {
                                      await store.syncCalendarsAndEvents();
                                    }
                                  },
                            icon: store.isSyncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    hasCalPerm
                                        ? Icons.sync_rounded
                                        : Icons.lock_open_rounded,
                                  ),
                            label: Text(
                              store.isSyncing
                                  ? 'Menyinkronkan...'
                                  : hasCalPerm
                                      ? 'Sinkronkan Sekarang'
                                      : 'Izinkan & Hubungkan Kalender',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Multi-calendar list
                  PersonaSectionHeading(
                    title: 'Daftar Kalender (${calendars.length})',
                  ),
                  const SizedBox(height: 8),
                  if (calendars.isEmpty)
                    StationerySurface(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        hasCalPerm
                            ? 'Belum ada kalender Google yang disinkronkan di perangkat ini.'
                            : 'Aktifkan izin kalender di atas untuk menampilkan daftar kalender Google kamu.',
                        style: textTheme.bodySmall
                            ?.copyWith(color: tokens.inkMuted),
                      ),
                    )
                  else
                    ...calendars.map((cal) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: StationerySurface(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: cal.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            cal.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodyMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (cal.isDefaultWrite) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: tokens.accentSoft,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              'Default',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                fontSize: 9.5,
                                                color: tokens.accent,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '${cal.subtitle}${cal.isWritable ? '' : ' · Hanya-baca'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: tokens.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (cal.isWritable && !cal.isDefaultWrite)
                                IconButton(
                                  tooltip: 'Jadikan kalender default simpan',
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    store.setDefaultWriteCalendar(cal.id);
                                  },
                                  icon: Icon(
                                    Icons.star_border_rounded,
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              Switch.adaptive(
                                value: cal.isVisible,
                                onChanged: (_) {
                                  HapticFeedback.selectionClick();
                                  store.toggleCalendarVisibility(cal.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 14),
                  const PersonaSectionHeading(title: 'Notifikasi Lokal'),
                  const SizedBox(height: 8),
                  StationerySurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Aktifkan Pengingat Lokal',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            store.notificationPermissionGranted
                                ? 'Notifikasi AlarmManager aktif untuk tugas & jadwal lokal'
                                : 'Ketuk untuk izinkan notifikasi di Android 13+',
                            style: textTheme.bodySmall
                                ?.copyWith(color: tokens.inkMuted),
                          ),
                          value: store.localRemindersEnabled,
                          onChanged: (val) async {
                            if (val &&
                                !store.notificationPermissionGranted &&
                                store.isCalendarSupported) {
                              await store.requestNotificationPermission();
                            }
                            await store.setLocalRemindersEnabled(val);
                          },
                        ),
                        const Divider(height: 1),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Notifikasi Event Google Ganda',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            'Matikan jika kamu sudah memakai notifikasi aplikasi Google Calendar',
                            style: textTheme.bodySmall
                                ?.copyWith(color: tokens.inkMuted),
                          ),
                          value: store.remindGoogleEventsLocally,
                          onChanged: store.localRemindersEnabled
                              ? (val) =>
                                  store.setRemindGoogleEventsLocally(val)
                              : null,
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
    );
  }
}
