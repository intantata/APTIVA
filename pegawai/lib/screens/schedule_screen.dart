import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../widgets/common.dart';
import 'home_screen.dart' show shiftIcon;

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final List<DateTime> _week;
  late int _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    _week = List.generate(5, (i) => DateTime(monday.year, monday.month, monday.day + i));
    _selected = now.weekday <= 5 ? now.weekday - 1 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final dept = context.watch<AuthProvider>().employee?.department ?? '';
    final selectedDate = _week[_selected];
    final selectedSchedule = data.scheduleFor(selectedDate);

    String unit(Schedule s) => (s.note != null && s.note!.isNotEmpty) ? s.note! : dept;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: data.loadSchedules,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            const Center(
              child: Text('Jadwal Kerja', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
            ),
            const SizedBox(height: 26),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.brown,
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('JADWAL MINGGU INI',
                      style: TextStyle(color: AppColors.tan, fontSize: 11, letterSpacing: 2)),
                  SizedBox(height: 12),
                  Text('Jadwal Shift Pegawai',
                      style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  SizedBox(height: 10),
                  Text('Pilih tanggal kalender untuk melihat detail',
                      style: TextStyle(color: AppColors.sand, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                for (var i = 0; i < _week.length; i++) ...[
                  Expanded(child: _dayChip(i)),
                  if (i != _week.length - 1) const SizedBox(width: 10),
                ],
              ],
            ),
            if (data.error != null) ...[
              const SizedBox(height: 16),
              ErrorBanner(data.error!, onRetry: data.loadSchedules),
            ],
            const SizedBox(height: 28),
            const Text('Detail Shift Terpilih',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            _detailCard(selectedDate, selectedSchedule, unit),
            const SizedBox(height: 28),
            const Text('Semua Jadwal Minggu Ini',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            for (var i = 0; i < _week.length; i++) ...[
              _listTile(i, data.scheduleFor(_week[i]), unit),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dayChip(int i) {
    final d = _week[i];
    final sel = i == _selected;
    return GestureDetector(
      onTap: () => setState(() => _selected = i),
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          color: sel ? AppColors.brown : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: sel ? AppColors.brown : AppColors.line, width: 1.5),
          boxShadow: sel
              ? const [BoxShadow(color: Color(0x333E2A1F), blurRadius: 12, offset: Offset(0, 6))]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(weekdayAbbr[d.weekday - 1],
                style: TextStyle(
                    color: sel ? Colors.white : AppColors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Text('${d.day}',
                style: TextStyle(
                    color: sel ? Colors.white : AppColors.brown,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _detailCard(DateTime d, Schedule? s, String Function(Schedule) unit) {
    final dayName = weekdayFull[d.weekday - 1];
    if (s == null) {
      return AppCard(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.sand,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.event_busy_rounded, color: AppColors.brownMid, size: 36),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dayName, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  const SizedBox(height: 4),
                  const Text('Tidak ada jadwal',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: AppColors.brown,
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(Icons.access_time_rounded, color: Colors.white, size: 38),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dayName, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 4),
                Text(s.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('${dots(s.start)} – ${dots(s.end)}',
                    style: const TextStyle(color: AppColors.muted)),
                Text(unit(s), style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
          const Icon(Icons.check_circle_outline_rounded, color: AppColors.green, size: 36),
        ],
      ),
    );
  }

  Widget _listTile(int i, Schedule? s, String Function(Schedule) unit) {
    final dayName = weekdayFull[_week[i].weekday - 1];
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      onTap: () => setState(() => _selected = i),
      child: Row(
        children: [
          IconBox(s == null ? Icons.event_busy_rounded : shiftIcon(s.title), size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dayName, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                const SizedBox(height: 2),
                Text(s?.title ?? 'Tidak ada jadwal',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  s == null ? 'Libur' : '${dots(s.start)} – ${dots(s.end)} • ${unit(s)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.tan),
        ],
      ),
    );
  }
}
