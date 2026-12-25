class AppConfig {
  /// Ganti lewat: flutter run --dart-define=API_URL=http://192.168.1.10:8000/api
  /// Emulator Android -> http://10.0.2.2:8000/api (bawaan). HP asli -> IP laptop.
  static const apiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://strongbox-uninstall-motto.ngrok-free.dev/api',
  );

  /// Verifikasi gerakan (kedip + tengok kiri/kanan) sebelum foto diambil.
  /// Matikan hanya untuk uji coba: flutter run --dart-define=LIVENESS=false
  static const requireLiveness = bool.fromEnvironment('LIVENESS', defaultValue: true);

  /// Urutan gerakan diacak setiap kali (lebih sulit dipalsukan). Bawaan: tetap kanan -> kiri -> kedip.
  /// Aktifkan: flutter run --dart-define=RANDOM_LIVENESS=true
  static const randomizeLiveness = bool.fromEnvironment('RANDOM_LIVENESS', defaultValue: false);

  /// Membalik tampilan LANGSUNG kamera depan. Bawaan false: pustaka kamera sudah menampilkan kamera depan
  /// seperti cermin (geser kanan -> gambar ikut ke kanan). Kalau di HP-mu masih terbalik (geser kanan, gambar ke kiri):
  /// flutter run --dart-define=FLIP_PREVIEW=true
  static const flipLivePreview = bool.fromEnvironment('FLIP_PREVIEW', defaultValue: false);
}