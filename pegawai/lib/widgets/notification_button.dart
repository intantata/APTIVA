import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../providers/data_provider.dart';
import 'common.dart';

/// Satu baris di halaman notifikasi.
class _Notif {
  final String key; // berubah kalau isinya berubah, jadi dianggap baru lagi
  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  final String? note;
  _Notif(this.key, this.icon, this.color, this.title, this.detail, this.note);
}

String _date(String? s) {
  final d = DateTime.tryParse(s ?? '');
  return d == null ? '-' : indoDate(d);
}

Future<List<Map<String, dynamic>>> _fetchNews() async {
  try {
    final res = await ApiClient.instance.get('/announcements');
    return (res['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  } on ApiException {
    return [];
  }
}

/// Pengumuman admin, keputusan cuti, lalu jadwal kerja.
List<_Notif> _build(DataProvider data, List<Map<String, dynamic>> news) => [
      for (final a in news)
        _Notif(
          'p:${a['id']}',
          Icons.campaign_rounded,
          AppColors.brown,
          '${a['title']}',
          '${a['message']}',
          null,
        ),
      for (final l in data.leaves)
        if (l.status == 'Disetujui' || l.status == 'Ditolak')
          _Notif(
            '${l.id}:${l.status}:${l.adminNote ?? ''}',
            l.status == 'Disetujui' ? Icons.check_circle_rounded : Icons.cancel_rounded,
            l.status == 'Disetujui' ? Colors.green : Colors.red,
            'Pengajuan ${l.type} ${l.status.toLowerCase()}',
            '${_date(l.startDate)} s.d. ${_date(l.endDate)}',
            l.adminNote,
          ),
      for (final j in data.schedules)
        _Notif(
          'j:${j.id}:${j.title}:${j.start}:${j.end}:${j.days.join(',')}:${j.date}:${j.note}',
          Icons.calendar_month_rounded,
          AppColors.brownMid,
          'Jadwal ${j.title}',
          '${j.date != null && j.date!.isNotEmpty ? _date(j.date) : j.days.join(', ')}\n'
              '${j.start} - ${j.end} WIB',
          j.note,
        ),
    ];

class NotificationButton extends StatefulWidget {
  final int employeeId;
  const NotificationButton({super.key, required this.employeeId});

  @override
  State<NotificationButton> createState() => _NotificationButtonState();
}

class _NotificationButtonState extends State<NotificationButton> {
  Set<String>? _seen; // null = belum selesai dibaca dari HP
  List<Map<String, dynamic>> _news = [];

  String get _prefsKey => 'seen_leave_notif_${widget.employeeId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final news = await _fetchNews();
    if (!mounted) return;
    _news = news;
    setState(() => _seen = (prefs.getStringList(_prefsKey) ?? []).toSet());
  }

  Future<void> _open() async {
    final data = context.read<DataProvider>();
    final navigator = Navigator.of(context);
    await Future.wait([data.loadLeaves(), data.loadSchedules()]); // ambil data terbaru
    final news = await _fetchNews();
    if (!mounted) return;
    _news = news;

    final keys = _build(data, _news).map((n) => n.key).toSet();
    final unread = keys.difference(_seen ?? {});

    setState(() => _seen = keys);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, keys.toList());

    navigator.push(MaterialPageRoute(
      builder: (_) => NotificationScreen(unread: unread, news: news),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final items = _build(context.watch<DataProvider>(), _news);
    final seen = _seen;
    final count = seen == null ? 0 : items.where((n) => !seen.contains(n.key)).length;

    return IconButton(
      tooltip: 'Notifikasi',
      onPressed: _open,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.notifications_none_rounded, size: 28),
      ),
    );
  }
}

class NotificationScreen extends StatelessWidget {
  final Set<String> unread;
  final List<Map<String, dynamic>> news;
  const NotificationScreen({super.key, required this.unread, required this.news});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final items = _build(data, news);
    // Yang belum dibaca ditaruh paling atas
    final sorted = [
      ...items.where((n) => unread.contains(n.key)),
      ...items.where((n) => !unread.contains(n.key)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: data.loadAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (sorted.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Text(
                  'Belum ada notifikasi.\nKeputusan cuti dan jadwal dari admin akan muncul di sini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            for (final n in sorted) ...[
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(n.icon, color: n.color, size: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(n.detail,
                              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                          if (n.note != null && n.note!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('Catatan admin: ${n.note}',
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                    if (unread.contains(n.key))
                      const Icon(Icons.circle, color: Colors.red, size: 10),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
