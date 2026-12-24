# APTIVA Mobile (Flutter) — aplikasi pegawai

Aplikasi ini **belum pernah dikompilasi** (tidak ada Flutter SDK di lingkungan pembuatnya). Kodenya mengikuti desain dan kontrak API
di `aptiva-backend-patch/README.md`. Kalau ada error saat `flutter run`, kirim pesan error-nya ke aku.

## 1. Buat proyek lalu salin kode
```
flutter create --org id.aptiva --project-name aptiva_mobile aptiva_mobile
```
Lalu **timpa** ke dalam folder `aptiva_mobile` hasil perintah itu:
- `pubspec.yaml`
- seluruh folder `lib/`
- folder `assets/` (taruh logo di `assets/logo.png`; bila belum ada, aplikasi menampilkan logo teks)

Lalu: `flutter pub get`

## 2. Android (wajib)
`android/app/src/main/AndroidManifest.xml` — tambahkan di atas `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```
dan pada tag `<application ...>` tambahkan atribut (agar boleh HTTP biasa saat pengembangan):
```xml
android:usesCleartextTraffic="true"
android:label="APTIVA"
```
`android/app/build.gradle` (atau `build.gradle.kts`): atur `minSdk` ke **23** (`minSdk = 23` / `minSdkVersion 23`).

## 3. iOS (hanya jika dipakai)
`ios/Runner/Info.plist`: tambahkan `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSPhotoLibraryUsageDescription`
(isi teks alasan), dan izinkan HTTP lokal lewat `NSAppTransportSecurity` bila backend belum memakai HTTPS.

## 4. Alamat backend
Bawaan `http://10.0.2.2:8000/api` (emulator Android). Untuk HP asli, jalankan Laravel dengan
`php artisan serve --host=0.0.0.0 --port=8000` lalu:
```
flutter run --dart-define=API_URL=http://IP_LAPTOP:8000/api
```
HP dan laptop harus satu Wi-Fi, dan firewall laptop mengizinkan port 8000. Cek IP laptop dengan `ipconfig` (Windows) / `ifconfig`.
Pastikan `APP_URL` di `.env` Laravel juga memakai IP yang sama supaya foto profil bisa tampil.

## 5. Urutan uji
1. Backend jalan dan tes Postman sampai langkah 6 sudah lolos.
2. Login dengan ID pegawai (mis. `P001`) -> Beranda terisi nama pegawai dari database.
3. Tab Jadwal: tambahkan jadwal dari Postman/web admin (`POST /api/schedules`) lalu tarik layar ke bawah untuk refresh.
4. Presensi: izinkan lokasi dan kamera -> ambil foto -> Konfirmasi. Coba juga dengan wajah orang lain (harus ditolak) dan dari luar radius kantor.
5. Cuti: kirim pengajuan, setujui dari web admin, lalu refresh tab Cuti.

## Peta fitur -> layar -> endpoint
| Layar | Endpoint |
|---|---|
| Splash / Login | `GET /me`, `POST /login` |
| Beranda | `GET /attendances/today`, `GET /schedules` |
| Jadwal | `GET /schedules` |
| Presensi + Kamera | `GET /office-settings`, `POST /attendances/check-in`, `.../check-out` |
| Cuti | `GET /leaves`, `POST /leaves` |
| Profil | `GET /me`, `POST /me`, `POST /logout` |

## Batasan
- Pengecekan radius di aplikasi hanya untuk umpan balik cepat; keputusan akhir ada di server.
- Aplikasi menolak lokasi yang terdeteksi palsu (fake GPS) di Android, tapi itu bukan jaminan mutlak.
- Tidak ada notifikasi push; ikon lonceng hanya tampilan.
- Admin tidak bisa login di aplikasi ini (hanya akun pegawai).
