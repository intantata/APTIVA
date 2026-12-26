import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/data_provider.dart';
import 'common.dart';

/// Kunci notifikasi: berubah kalau status pengajuan berubah.
String _key(Leave l) => '${l.id}:${l.status}';

/// Hanya pengajuan yang sudah diputuskan admin, terbaru di atas.
List<Leave> _decided(List<Leave> all) =>
    all.where((l) => l.status == 'Disetujui' || l.status == 'Ditolak').toList();

class NotificationButton extends StatefulWidget {
  final int employeeId;
  const NotificationButton({super.key, required this.employeeId});

  @override
  State<NotificationButton> createState() => _NotificationButtonState();
}

class _NotificationButtonState extends State<NotificationButton> {
  Set<String>? _seen; // null = belum selesai dibaca dari HP

  String get _prefsKey => 'seen_leave_notif_${widget.employeeId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _seen = (prefs.getStringList(_prefsKey) ?? []).toSet());
  }

  Future<void> _open() async {
    final data = context.read<DataProvider>();
    final navigator = Navigator.of(context);
    await data.loadLeaves(); // ambil status terbaru
    if (!mounted) return;

    final keys = _decided(data.leaves).map(_key).toSet();
    final unread = keys.difference(_seen ?? {});

    setState(() => _seen = keys);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, keys.toList());

    navigator.push(MaterialPageRoute(
      builder: (_) => NotificationScreen(unread: unread),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final leaves = context.watch<DataProvider>().leaves;
    final seen = _seen;
    final count =
        seen == null ? 0 : _decided(leaves).where((l) => !seen.contains(_key(l))).length;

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
  const NotificationScreen({super.key, required this.unread});

  String _date(String? s) {
    final d = DateTime.tryParse(s ?? '');
    return d == null ? '-' : indoDate(d);
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final items = _decided(data.leaves);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: data.loadLeaves,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Text(
                  'Belum ada notifikasi.\nKeputusan cuti dari admin akan muncul di sini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            for (final l in items) ...[
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      l.status == 'Disetujui'
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: l.status == 'Disetujui' ? Colors.green : Colors.red,
                      size: 30,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pengajuan ${l.type} ${l.status.toLowerCase()}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_date(l.startDate)} s.d. ${_date(l.endDate)}',
                            style: const TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                          if (l.adminNote != null && l.adminNote!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('Catatan admin: ${l.adminNote}',
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                    if (unread.contains(_key(l)))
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