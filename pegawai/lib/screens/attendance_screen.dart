import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/data_provider.dart';
import '../widgets/common.dart';
import 'camera_screen.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool _busy = false;

  /// Ambil posisi saat ini, lengkap dengan penanganan izin & lokasi palsu.
  Future<Position> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw ApiException('GPS belum aktif. Aktifkan lokasi pada HP Anda.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      throw ApiException('Izin lokasi ditolak. Izinkan lokasi agar presensi dapat dilakukan.');
    }
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      throw ApiException('Izin lokasi ditolak permanen. Aktifkan lewat Pengaturan aplikasi.');
    }

    final pos = await _currentPosition();
    if (pos.isMocked) {
      throw ApiException('Lokasi palsu (fake GPS) terdeteksi. Nonaktifkan aplikasi lokasi palsu.');
    }
    return pos;
  }

  /// Coba akurasi tinggi dulu; kalau GPS lambat, turunkan akurasi, lalu pakai posisi terakhir (maks. 2 menit lalu).
  Future<Position> _currentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } on TimeoutException {
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } on TimeoutException {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 2)) {
          return last;
        }
        rethrow;
      }
    }
  }

  String _explain(Object e) {
    final type = e.runtimeType.toString();
    if (e is TimeoutException) {
      return 'GPS belum mendapat sinyal. Aktifkan GPS mode akurasi tinggi, lalu coba lagi di tempat terbuka.';
    }
    if (type.contains('PermissionDefinitionsNotFound')) {
      return 'Izin lokasi belum dideklarasikan di AndroidManifest.xml (ACCESS_FINE_LOCATION).';
    }
    if (type.contains('LocationServiceDisabled')) return 'GPS belum aktif. Aktifkan lokasi pada HP Anda.';
    return 'Tidak dapat membaca lokasi ($type).';
  }

  Future<void> _validateAndOpenCamera(bool isCheckIn) async {
    setState(() => _busy = true);
    try {
      final pos = await _getPosition();
      if (!mounted) return;

      // Sah bila berada di radius SALAH SATU lokasi presensi (kampus, kost, dst).
      final offices = context.read<DataProvider>().offices;
      if (offices.isNotEmpty) {
        OfficeSetting? nearest;
        var nearestDist = double.infinity;
        var inside = false;
        for (final o in offices) {
          final d = Geolocator.distanceBetween(
              pos.latitude, pos.longitude, o.latitude, o.longitude);
          if (d <= o.radiusM) inside = true;
          if (d < nearestDist) {
            nearestDist = d;
            nearest = o;
          }
        }
        if (!inside && nearest != null) {
          throw ApiException(
              'Anda berada di luar area presensi. Lokasi terdekat: ${nearest.name} (${nearestDist.round()} m, maksimal ${nearest.radiusM} m).');
        }
      }

      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => CameraScreen(
            isCheckIn: isCheckIn,
            latitude: pos.latitude,
            longitude: pos.longitude,
          ),
        ),
      );
      if (ok == true && mounted) {
        await context.read<DataProvider>().loadToday();
      }
    } on ApiException catch (e) {
      if (mounted) {
        await showInfoDialog(context, title: 'Validasi Gagal', message: e.message, success: false);
      }
    } catch (e) {
      if (mounted) {
        await showInfoDialog(
          context,
          title: 'Validasi Gagal',
          message: _explain(e),
          success: false,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DataProvider>();
    final a = data.today;
    final hasIn = a?.checkIn != null;
    final hasOut = a?.checkOut != null;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.brown,
        onRefresh: () async {
          await data.loadToday();
          await data.loadOffice();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
          children: [
            const Text('Presensi Wajah', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
            const SizedBox(height: 40),
            Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.sand,
                  border: Border.all(color: const Color(0xFFD9B99B), width: 5),
                ),
                child: const Icon(Icons.face_retouching_natural, color: AppColors.brownMid, size: 110),
              ),
            ),
            const SizedBox(height: 30),
            const Center(
              child: Text('Verifikasi Wajah', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 10),
            const Center(
              child: Text('Gunakan kamera depan dan posisikan wajah di dalam bingkai.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
            const SizedBox(height: 26),
            _row('Presensi Masuk', done: hasIn, time: a?.checkIn),
            const SizedBox(height: 12),
            _row('Presensi Pulang', done: hasOut, time: a?.checkOut),
            if (a != null && a.isLate) ...[
              const SizedBox(height: 14),
              _lateBanner(a),
            ],
            const SizedBox(height: 22),
            PrimaryButton(
              label: hasOut
                  ? 'Presensi Hari Ini Selesai'
                  : hasIn
                      ? 'Validasi Lokasi & Kamera (Pulang)'
                      : 'Validasi Lokasi & Kamera',
              icon: hasOut ? Icons.check_circle_outline : Icons.location_on_rounded,
              loading: _busy,
              onPressed: hasOut ? null : () => _validateAndOpenCamera(!hasIn),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                data.offices.isEmpty
                    ? 'Catatan: Anda harus berada di radius kantor untuk dapat membuka kamera presensi.'
                    : 'Catatan: Anda harus berada di radius lokasi presensi (${data.offices.map((o) => o.name).join(', ')}) untuk dapat membuka kamera presensi.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, {required bool done, String? time}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          done
              ? const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 30)
              : Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.tan, width: 2),
                  ),
                ),
          const SizedBox(width: 16),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          Text(done ? (time ?? '') : 'Belum tercatat',
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _lateBanner(Attendance a) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.sand,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Terlambat, melewati batas toleransi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 2),
          Text('Terlambat ${lateText(a.lateMinutes)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ],
      ),
    );
  }
}