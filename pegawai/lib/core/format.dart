import 'package:intl/intl.dart';

const weekdayAbbr = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const weekdayFull = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 11) return 'Selamat pagi,';
  if (h < 15) return 'Selamat siang,';
  if (h < 18) return 'Selamat sore,';
  return 'Selamat malam,';
}

String indoDate(DateTime d, [String pattern = 'EEEE, d MMMM yyyy']) =>
    DateFormat(pattern, 'id_ID').format(d);

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// "08:00" -> "08.00" (gaya desain)
String dots(String? hhmm) => hhmm == null ? '--.--' : hhmm.replaceAll(':', '.');

String hhmm(DateTime d) => DateFormat('HH:mm').format(d);

String lateText(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m Menit';
  return '$h Jam $m Menit';
}
