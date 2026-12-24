class AppConfig {
  /// Ganti lewat: flutter run --dart-define=API_URL=http://192.168.1.10:8000/api
  /// Emulator Android -> http://10.0.2.2:8000/api (bawaan). HP asli -> IP laptop.
  static const apiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  /// Verifikasi gerakan (kedip + tengok kiri/kanan) sebelum foto diambil.
  /// Matikan hanya untuk uji coba: flutter run --dart-define=LIVENESS=false
  static const requireLiveness = bool.fromEnvironment('LIVENESS', defaultValue: true);
}