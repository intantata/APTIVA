import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../models/models.dart';

class DataProvider extends ChangeNotifier {
  final _api = ApiClient.instance;

  Attendance? today;
  List<Schedule> schedules = [];
  List<Leave> leaves = [];
  List<OfficeSetting> offices = [];

  bool loading = false;
  String? error;

  void clear() {
    today = null;
    schedules = [];
    leaves = [];
    offices = [];
    error = null;
    notifyListeners();
  }

  Future<void> loadAll() async {
    loading = true;
    error = null;
    notifyListeners();

    await Future.wait([loadToday(), loadSchedules(), loadLeaves(), loadOffice()]);

    loading = false;
    notifyListeners();
  }

  Future<void> loadToday() => _guard(() async {
        final res = await _api.get('/attendances/today');
        today = res['data'] is Map
            ? Attendance.fromJson(Map<String, dynamic>.from(res['data']))
            : null;
      });

  Future<void> loadSchedules() => _guard(() async {
        final res = await _api.get('/schedules');
        schedules = (res['data'] as List? ?? [])
            .map((e) => Schedule.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });

  Future<void> loadLeaves() => _guard(() async {
        final res = await _api.get('/leaves');
        leaves = (res['data'] as List? ?? [])
            .map((e) => Leave.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      });

  Future<void> loadOffice() => _guard(() async {
        final res = await _api.get('/office-settings');
        final raw = res['data'];
        offices = (raw is List ? raw : const [])
            .map((e) => OfficeSetting.fromJson(e))
            .whereType<OfficeSetting>()
            .toList();
      });

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } on ApiException catch (e) {
      error = e.message;
    }
    notifyListeners();
  }

  /// Jadwal untuk tanggal tertentu (tanggal khusus didahulukan, lalu jadwal harian reguler).
  Schedule? scheduleFor(DateTime d) {
    final iso = isoDate(d);
    final idx = d.weekday - 1; // 0 = Senin ... 6 = Minggu

    // 1. Jadwal untuk tanggal khusus
    for (final s in schedules) {
      if (s.date == iso) return s;
    }

    // 2. Jadwal berulang per hari, shift didahulukan dari reguler
    Schedule? reguler;
    for (final s in schedules) {
      final tanpaTanggal = s.date == null || s.date!.isEmpty;
      if (!tanpaTanggal || !s.days.any((x) => _dayIndex(x) == idx)) continue;
      if (s.type.toLowerCase() != 'reguler') return s;
      reguler ??= s;
    }
    return reguler;
  }

  /// Kirim presensi masuk/pulang (foto + lokasi). Mengembalikan pesan dari server.
  Future<String> submitPresence({
    required bool checkIn,
    required String photoPath,
    required double lat,
    required double lng,
  }) async {
    final form = FormData.fromMap({
      'photo': await MultipartFile.fromFile(photoPath, filename: 'photo.jpg'),
      'latitude': lat,
      'longitude': lng,
    });

    final res = await _api.post(
      checkIn ? '/attendances/check-in' : '/attendances/check-out',
      data: form,
    );

    if (res['data'] is Map) {
      today = Attendance.fromJson(Map<String, dynamic>.from(res['data']));
      notifyListeners();
    }
    return res['message']?.toString() ?? 'Presensi berhasil dicatat.';
  }

  Future<void> submitLeave({
    required String type,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    await _api.post('/leaves', data: {
      'type': type,
      'start_date': startDate,
      'end_date': endDate,
      'reason': reason,
    });
    await loadLeaves();
  }
}

/// Ubah nama hari dari format apa pun ke indeks 0..6 (Senin..Minggu).
int? _dayIndex(String raw) {
  final s = raw.trim().toLowerCase();
  const names = [
    ['sen', 'senin', 'mon', 'monday', '1'],
    ['sel', 'selasa', 'tue', 'tuesday', '2'],
    ['rab', 'rabu', 'wed', 'wednesday', '3'],
    ['kam', 'kamis', 'thu', 'thursday', '4'],
    ['jum', 'jumat', "jum'at", 'fri', 'friday', '5'],
    ['sab', 'sabtu', 'sat', 'saturday', '6'],
    ['min', 'minggu', 'sun', 'sunday', '7', '0'],
  ];
  for (var i = 0; i < names.length; i++) {
    if (names[i].contains(s)) return i;
  }
  return null;
}