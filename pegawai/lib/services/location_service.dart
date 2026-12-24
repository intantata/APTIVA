import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';

class LocationService {
  // Titik koordinat pusat kantor (Rumah)
   ///static const double officeLat = -7.696326;
   ///static const double officeLng = 110.874811;

   /// Titik koordinat pusat (Kost Putri Cemara)
   // static const double officeLat = -7.7575902;
   // static const double officeLng = 110.355062;

   /// Titik koordinat pusat (Bento)
   static const double officeLat = -7.7583441;
   static const double officeLng = 110.3567657;
  
  // Radius maksimal yang diizinkan untuk absen (dalam meter)
  static const double maxRadius = 100.0;

  /// Meminta izin dan mengambil posisi saat ini
  static Future<Position?> getCurrentPosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 1. Cek apakah GPS aktif
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('Layanan lokasi tidak aktif.');
      return null;
    }

    // 2. Cek izin akses lokasi
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('Izin lokasi ditolak.');
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('Izin lokasi ditolak secara permanen.');
      return null;
    }

    // 3. Ambil posisi saat ini
    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  /// Mengecek apakah lokasi user berada di dalam radius kantor
  static bool isWithinOfficeRadius(Position currentPosition) {
    double distanceInMeters = Geolocator.distanceBetween(
      currentPosition.latitude,
      currentPosition.longitude,
      officeLat,
      officeLng,
    );
    
    debugPrint('Jarak dari kantor: $distanceInMeters meter');
    return distanceInMeters <= maxRadius;
  }
}