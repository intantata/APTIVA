import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/data_provider.dart';
import '../widgets/common.dart';

class LeaveScreen extends StatefulWidget {
  const LeaveScreen({super.key});

  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen> {
  static const _types = ['Cuti Tahunan', 'Izin', 'Sakit', 'Cuti Lainnya'];

  String _type = _types.first;
  DateTime? _start;
  DateTime? _end;
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final now = DateTime.now();
    final initial = (isStart ? _start : _end) ?? _start ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 30)),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (d == null) return;
    setState(() {
      if (isStart) {
        _start = d;
        if (_end != null && _end!.isBefore(d)) _end = d;
      } else {
        _end = d;
      }
    });
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    String? err;
    if (_start == null || _end == null) {
      err = 'Tanggal mulai dan selesai wajib dipilih.';
    } else if (_end!.isBefore(_start!)) {
      err = 'Tanggal selesai tidak boleh sebelum tanggal mulai.';
    } else if (reason.isEmpty) {
      err = 'Alasan pengajuan wajib diisi.';
    }
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }

    setState(() => _busy = true);
    try {
      await context.read<DataProvider>().submitLeave(
            type: _type,
            startDate: isoDate(_start!),
            endDate: isoDate(_end!),
            reason: reason,
          );
      if (!mounted) return;
      setState(() {
        _start = null;
        _end = null;
        _reason.clear();
        _type = _types.first;
      });
      await showInfoDialog(context,
          title: 'Terkirim', message: 'Pengajuan berhasil dikirim dan menunggu persetujuan admin.');
    } on ApiException catch (e) {
      if (mounted) {
        await showInfoDialog(context, title: 'Gagal', message: e.message, success: false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      );

  Widget _dateField(String hint, DateTime? value, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line, width: 1.3),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value == null ? hint : indoDate(value, 'd MMM yyyy'),
                style: TextStyle(
                  color: value == null ? AppColors.hint : AppColors.text,
                  fontSize: 14,
                ),
              ),
            ),
            const Icon(Icons.calendar_month_rounded, color: AppColors.brown, size: 22),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'Disetujui':
        return AppColors.green;
      case 'Ditolak':
        return AppColors.red;
      default:
        return AppColors.brownMid;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final Leave? last = data.leaves.isEmpty ? null : data.leaves.first;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: data.loadLeaves,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
          children: [
            const Text('Pengajuan Cuti', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
            const SizedBox(height: 28),
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Text('Ajukan Izin / Cuti',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 6),
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Text('Isi formulir berikut untuk mengajukan cuti.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
            const SizedBox(height: 22),
            _label('Jenis Pengajuan'),
            Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.line, width: 1.3),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _type,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.brown),
                  style: const TextStyle(fontSize: 16, color: AppColors.text),
                  items: [
                    for (final t in _types) DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Tanggal Mulai'),
                      _dateField('Pilih tanggal', _start, () => _pick(true)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Tanggal Selesai'),
                      _dateField('Pilih tanggal', _end, () => _pick(false)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _label('Alasan Pengajuan'),
            TextField(
              controller: _reason,
              minLines: 5,
              maxLines: 5,
              decoration: aptivaInput(hint: 'Tuliskan alasan pengajuan cuti secara rinci...'),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Kirim Pengajuan',
              icon: Icons.send_rounded,
              loading: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 20),
            AppCard(
              child: Row(
                children: [
                  const IconBox(Icons.info_outline_rounded, size: 56),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Status pengajuan terakhir',
                            style: TextStyle(color: AppColors.muted, fontSize: 12)),
                        const SizedBox(height: 4),
                        if (last == null)
                          const Text('Belum ada pengajuan',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))
                        else ...[
                          Text(last.status,
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: _statusColor(last.status))),
                          const SizedBox(height: 2),
                          Text(
                            '${last.type} • ${last.startDate ?? '-'} s/d ${last.endDate ?? '-'}',
                            style: const TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                          if (last.adminNote != null && last.adminNote!.isNotEmpty)
                            Text('Catatan admin: ${last.adminNote}',
                                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
