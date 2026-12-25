import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/presence_flow.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../widgets/common.dart';
import 'main_shell.dart';

IconData shiftIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('malam')) return Icons.nightlight_round;
  if (n.contains('siang') || n.contains('sore')) return Icons.wb_twilight_rounded;
  return Icons.wb_sunny_outlined;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final data = context.watch<DataProvider>();
    final emp = auth.employee;
    final now = DateTime.now();
    final todaySchedule = data.scheduleFor(now);

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: data.loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          children: [
            Row(
              children: [
                Avatar(url: emp?.photoUrl, size: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(greeting(now),
                          style: const TextStyle(color: AppColors.muted, fontSize: 14)),
                      Text(emp?.name ?? auth.user?.name ?? '-',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                      Text('ID: ${emp?.number ?? '-'}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.notifications_none_rounded, size: 28),
                  onPressed: () => ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Belum ada notifikasi.'))),
                ),
              ],
            ),
            const SizedBox(height: 26),
            const Text('Ringkasan Hari Ini',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(indoDate(now), style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 18),
            if (data.error != null) ErrorBanner(data.error!, onRetry: data.loadAll),
            _StatusCard(attendance: data.today),
            const SizedBox(height: 28),
            const SectionTitle('Akses Cepat'),
            const SizedBox(height: 14),
            Row(
              children: [
                _QuickTile(kScanIcon, 'Presensi', 'Scan wajah', 2),
                const SizedBox(width: 12),
                _QuickTile(Icons.calendar_month_rounded, 'Jadwal', 'Lihat shift', 1),
                const SizedBox(width: 12),
                _QuickTile(Icons.event_note_rounded, 'Pengajuan Cuti', 'Ajukan cuti', 3),
              ],
            ),
            const SizedBox(height: 28),
            SectionTitle('Jadwal Hari Ini', action: 'Lihat semua', onAction: () => shellTab.value = 1),
            const SizedBox(height: 14),
            _TodayScheduleCard(schedule: todaySchedule, employee: emp),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final Attendance? attendance;
  const _StatusCard({required this.attendance});

  @override
  Widget build(BuildContext context) {
    final a = attendance;
    final String pill;
    final String info;
    if (a == null || a.checkIn == null) {
      pill = 'Belum Presensi';
      info = 'Kamu belum melakukan presensi masuk.';
    } else if (a.checkOut != null) {
      pill = 'Selesai';
      info = 'Presensi hari ini sudah selesai. Terima kasih!';
    } else if (a.isLate) {
      pill = 'Terlambat';
      info = 'Presensi masuk tercatat, terlambat ${lateText(a.lateMinutes)}.';
    } else {
      pill = 'Sudah Masuk';
      info = 'Presensi masuk tercatat pukul ${a.checkIn}.';
    }
    final done = a?.checkOut != null;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.brown,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('STATUS PRESENSI',
                  style: TextStyle(
                      color: Colors.white, fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.brownMid,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(pill, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(Icons.access_time_rounded, color: AppColors.tan, size: 38),
              const SizedBox(width: 14),
              Text(a?.checkIn ?? '--:--',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 14),
          Text(info, style: const TextStyle(color: AppColors.sand, fontSize: 13)),
          const SizedBox(height: 18),
          Row(
            children: [
              _TimeCol('Jam Masuk', a?.checkIn ?? '--:--'),
              const SizedBox(width: 40),
              _TimeCol('Jam Pulang', a?.checkOut ?? '--:--'),
            ],
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: done ? 'Presensi Selesai' : (a?.checkIn == null ? 'Mulai Presensi' : 'Presensi Pulang'),
            icon: kScanIcon,
            light: true,
            onPressed: done ? null : () => startPresence(context),
          ),
        ],
      ),
    );
  }
}

class _TimeCol extends StatelessWidget {
  final String label;
  final String value;
  const _TimeCol(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.tan, fontSize: 12)),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
        ],
      );
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  final int tab;
  const _QuickTile(this.icon, this.title, this.sub, this.tab);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: () {
          if (tab == 2) {
            startPresence(context);
          } else {
            shellTab.value = tab;
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.brownMid, size: 30),
            const SizedBox(height: 18),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

class _TodayScheduleCard extends StatelessWidget {
  final Schedule? schedule;
  final Employee? employee;
  const _TodayScheduleCard({required this.schedule, required this.employee});

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    if (s == null) {
      return const AppCard(
        child: Row(
          children: [
            IconBox(Icons.event_busy_rounded, size: 56),
            SizedBox(width: 16),
            Expanded(
              child: Text('Tidak ada jadwal kerja hari ini.',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }
    return AppCard(
      onTap: () => shellTab.value = 1,
      child: Row(
        children: [
          IconBox(shiftIcon(s.title), size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${dots(s.start)} – ${dots(s.end)} WIB',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 4),
                Text(
                  (s.note != null && s.note!.isNotEmpty) ? s.note! : (employee?.department ?? ''),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.brownMid),
        ],
      ),
    );
  }
}
