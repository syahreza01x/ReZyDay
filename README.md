# ReZyDay

Aplikasi agenda, jadwal Google Calendar, tugas harian, dan catatan/jurnal pribadi berbasis Flutter (**offline-first SQLite**) dengan tampilan dual tema **Persona 3 Reload (S.E.E.S. Light Mode)** dan **Persona 5 Royal (Phantom Dark Mode)**.

## Fitur Utama

- **Sinkronisasi Google Calendar Dua Arah (Native Android)** — Baca & tulis langsung ke akun Google Calendar yang sudah login di HP lewat `CalendarContract`, tanpa setup Google Cloud Console/OAuth. Mendukung multi-kalender, filter visibilitas kalender, pemilihan kalender tujuan default, serta event *all-day* dan berulang (`RRULE`).
- **Agenda Hari Ini & Kalender Bulanan** — Strip pemilih 7 hari, ringkasan jadwal/tugas/catatan harian, grid kalender bulanan dengan titik warna asli Google Calendar, dan pull-to-refresh.
- **Catatan / Jurnal Harian** — Tulis catatan per tanggal dengan stamp mood (`Mantap`, `Tenang`, `Biasa`, `Capek`, `Berat`), tag cepat, dan pencarian instan.
- **Daftar Tugas & Pengingat Lokal** — Checklist harian dengan prioritas, penanda tugas tertunda (*overdue*), dan pengingat lokal berbasis `AlarmManager` (tetap aktif setelah HP restart).
- **Quick Settings Tile (`Catat Agenda`)** — Shortcut di Pusat Kontrol Android untuk membuka form tambah cepat **Jadwal / Tugas / Catatan**.
- **Dual Theme Persona (`P3R ↔ P5R`)** — Switch instan antara light mode S.E.E.S. dan dark mode Phantom Thieves dengan animasi layar 120Hz.

## Menjalankan Project

1. Pastikan Flutter SDK (`3.24.0` / Dart `>=3.5.0`) dan JDK 21 terpasang (cek `android/gradle.properties`).
2. Jalankan:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   flutter run
   ```
3. Build APK release ARM64:
   ```bash
   flutter build apk --release --target-platform android-arm64
   ```
