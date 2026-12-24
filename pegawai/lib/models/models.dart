String? _str(dynamic v) => v?.toString();
int _int(dynamic v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
double? _dbl(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

String? _dateOnly(dynamic v) {
  final s = _str(v);
  if (s == null || s.length < 10) return s;
  return s.substring(0, 10);
}

String? _hm(dynamic v) {
  final s = _str(v);
  if (s == null || s.isEmpty) return null;
  return s.length >= 5 ? s.substring(0, 5) : s;
}

class Employee {
  final int id;
  final String number;
  final String name;
  final String? email;
  final String? phone;
  final String department;
  final String position;
  final String status;
  final String? photoUrl;
  final bool faceRegistered;

  Employee({
    required this.id,
    required this.number,
    required this.name,
    this.email,
    this.phone,
    required this.department,
    required this.position,
    required this.status,
    this.photoUrl,
    required this.faceRegistered,
  });

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: _int(j['id']),
        number: _str(j['employee_number']) ?? '',
        name: _str(j['name']) ?? '-',
        email: _str(j['email']),
        phone: _str(j['phone']),
        department: _str(j['department']) ?? '-',
        position: _str(j['position']) ?? '-',
        status: _str(j['status']) ?? 'active',
        photoUrl: _str(j['photo_url']),
        faceRegistered: j['face_registered'] == true,
      );
}

class AuthUser {
  final int id;
  final String name;
  final String? email;
  final String role;
  final Employee? employee;

  AuthUser({required this.id, required this.name, this.email, required this.role, this.employee});

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
        id: _int(j['id']),
        name: _str(j['name']) ?? '-',
        email: _str(j['email']),
        role: _str(j['role']) ?? 'employee',
        employee: j['employee'] is Map
            ? Employee.fromJson(Map<String, dynamic>.from(j['employee']))
            : null,
      );
}

class Attendance {
  final int id;
  final String? date;
  final String? checkIn;
  final String? checkOut;
  final String status;
  final int lateMinutes;

  Attendance({
    required this.id,
    this.date,
    this.checkIn,
    this.checkOut,
    required this.status,
    required this.lateMinutes,
  });

  bool get isLate => status == 'terlambat';

  factory Attendance.fromJson(Map<String, dynamic> j) => Attendance(
        id: _int(j['id']),
        date: _dateOnly(j['date']),
        checkIn: _hm(j['check_in']),
        checkOut: _hm(j['check_out']),
        status: _str(j['status']) ?? 'hadir',
        lateMinutes: _int(j['late_minutes']),
      );
}

class Schedule {
  final int id;
  final String type;
  final String? shiftName;
  final String start;
  final String end;
  final List<String> days;
  final String? date;
  final String? note;

  Schedule({
    required this.id,
    required this.type,
    this.shiftName,
    required this.start,
    required this.end,
    required this.days,
    this.date,
    this.note,
  });

  String get title => (shiftName != null && shiftName!.isNotEmpty) ? shiftName! : type;

  factory Schedule.fromJson(Map<String, dynamic> j) => Schedule(
        id: _int(j['id']),
        type: _str(j['type']) ?? 'Reguler',
        shiftName: _str(j['shift_name']),
        start: _hm(j['start_time']) ?? '--:--',
        end: _hm(j['end_time']) ?? '--:--',
        days: (_str(j['days']) ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        date: _dateOnly(j['date']),
        note: _str(j['note']),
      );
}

class Leave {
  final int id;
  final String type;
  final String? startDate;
  final String? endDate;
  final String reason;
  final String status;
  final String? adminNote;

  Leave({
    required this.id,
    required this.type,
    this.startDate,
    this.endDate,
    required this.reason,
    required this.status,
    this.adminNote,
  });

  factory Leave.fromJson(Map<String, dynamic> j) => Leave(
        id: _int(j['id']),
        type: _str(j['type']) ?? '-',
        startDate: _dateOnly(j['start_date']),
        endDate: _dateOnly(j['end_date']),
        reason: _str(j['reason']) ?? '',
        status: _str(j['status']) ?? 'Menunggu',
        adminNote: _str(j['admin_note']),
      );
}

class OfficeSetting {
  final int id;
  final String name;
  final double latitude;
  final double longitude;
  final int radiusM;
  final int toleranceMinutes;

  OfficeSetting({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusM,
    required this.toleranceMinutes,
  });

  static OfficeSetting? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final lat = _dbl(raw['latitude']);
    final lng = _dbl(raw['longitude']);
    if (lat == null || lng == null) return null;
    return OfficeSetting(
      id: _int(raw['id']),
      name: _str(raw['name']) ?? 'Lokasi presensi',
      latitude: lat,
      longitude: lng,
      radiusM: _int(raw['radius_m'], 100),
      toleranceMinutes: _int(raw['tolerance_minutes'], 15),
    );
  }
}
