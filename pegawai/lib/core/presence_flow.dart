import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/data_provider.dart';
import '../screens/camera_screen.dart';
import '../widgets/common.dart';
import 'api_client.dart';
import 'theme.dart';

bool _running = false;

/// Dipanggil saat ikon wajah (atau "Mulai Presensi") ditekan.
/// Baca status terbaru dari server -> cek lokasi -> langsung buka kamera. Tanpa layar perantara.
/// Status dibaca dari server, jadi presensi masuk dari HP lain ikut terbaca dan presensi pulang tetap bisa dilakukan.
Future<void> startPresence(BuildContext context) async {
  if (_running) return;
  _running = true;

  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final data = context.read<DataProvider>();
  var loadingOpen = false;

  void openLoading() {
    loadingOpen = true;
    showDialog<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.brown),
                  SizedBox(height: 16),
                  Text('Memeriksa lokasi...',
                      style: TextStyle(color: AppColors.text, fontSize: 14)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void closeLoading() {
    if (loadingOpen) {
      loadingOpen = false;
      navigator.pop();
    }
  }

  try {
    openLoading();
    await Future.wait([data.loadToday(), data.loadOffice()]);

    final today = data.today;
    if (today?.checkOut != null) {
      closeLoading();
      messenger.showSnackBar(
        const SnackBar(content: Text('Presensi hari ini sudah selesai.')),
      );
      return;
    }
    final isCheckIn = today?.checkIn == null;

    final pos = await _getPosition();
    _ensureInsideArea(pos, data.offices);
    closeLoading();

    final ok = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          isCheckIn: isCheckIn,
          latitude: pos.latitude,
          longitude: pos.longitude,
        ),
      ),
    );
    if (ok == true) await data.loadToday();
  } on ApiException catch (e) {
    closeLoading();
    await showInfoDialog(navigator.context,
        title: 'Presensi Gagal', message: e.message, success: false);
  } catch (e) {
    closeLoading();
    await showInfoDialog(navigator.context,
        title: 'Presensi Gagal', message: _explain(e), success: false);
  } finally {
    closeLoading();
    _running = false;
  }
}

/// Sah bila berada di radius SALAH SATU lokasi presensi (kampus, kost, dst).
void _ensureInsideArea(Position pos, List<OfficeSetting> offices) {
  if (offices.isEmpty) return;
  OfficeSetting? nearest;
  var nearestDist = double.infinity;
  var inside = false;
  for (final o in offices) {
    final d = Geolocator.distanceBetween(pos.latitude, pos.longitude, o.latitude, o.longitude);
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

/// Akurasi tinggi dulu; kalau GPS lambat, turunkan akurasi, lalu pakai posisi terakhir (maks. 2 menit lalu).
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
