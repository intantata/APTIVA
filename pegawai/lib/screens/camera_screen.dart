import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/liveness.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../widgets/common.dart';

enum _Phase { idle, running, capturing, captured }

class CameraScreen extends StatefulWidget {
  final bool isCheckIn;
  final double latitude;
  final double longitude;

  const CameraScreen({
    super.key,
    required this.isCheckIn,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  static const _orientations = <DeviceOrientation, int>{
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };
  static const _timeLimit = Duration(seconds: 30);

  CameraController? _controller;
  CameraDescription? _camera;
  String? _initError;

  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true, // probabilitas mata terbuka
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.25,
    ),
  );

  _Phase _phase = _Phase.idle;
  LivenessChallenge _challenge = LivenessChallenge();
  String? _hint;
  int _frontalFrames = 0;
  bool _detecting = false;
  Timer? _timeout;

  XFile? _shot;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _controller?.dispose();
    _detector.close();
    super.dispose();
  }

  Future<void> _initCamera() async {
    setState(() => _initError = null);
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        setState(() => _initError = 'Kamera tidak ditemukan pada perangkat ini.');
        return;
      }
      final cam = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cams.first,
      );
      final c = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: false,
        // ML Kit butuh NV21 (Android) / BGRA8888 (iOS) untuk aliran gambar.
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _camera = cam;
        _controller = c;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _initError = e.code.toLowerCase().contains('denied')
          ? 'Izin kamera ditolak. Aktifkan izin kamera di Pengaturan aplikasi.'
          : 'Kamera tidak dapat dibuka (${e.description ?? e.code}).');
    } catch (e) {
      if (mounted) setState(() => _initError = 'Kamera tidak dapat dibuka.');
    }
  }

  /* ------------------------- verifikasi gerakan ------------------------- */

  Future<void> _startChallenge() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;

    _challenge = LivenessChallenge();
    _frontalFrames = 0;
    setState(() {
      _shot = null;
      _phase = _Phase.running;
      _hint = _challenge.currentStep!.instruction;
    });

    try {
      await c.startImageStream(_onImage);
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _hint = 'Gagal memulai kamera. Coba lagi.';
        });
      }
      return;
    }
    _timeout?.cancel();
    _timeout = Timer(_timeLimit, _onTimeout);
  }

  Future<void> _stopStream() async {
    final c = _controller;
    if (c != null && c.value.isStreamingImages) {
      try {
        await c.stopImageStream();
      } catch (_) {}
    }
  }

  Future<void> _cancelChallenge() async {
    _timeout?.cancel();
    await _stopStream();
    if (mounted) {
      setState(() {
        _phase = _Phase.idle;
        _hint = null;
      });
    }
  }

  Future<void> _onTimeout() async {
    if (_phase != _Phase.running) return;
    await _stopStream();
    if (mounted) {
      setState(() {
        _phase = _Phase.idle;
        _hint = 'Waktu habis. Tekan "Mulai Verifikasi" untuk mengulang.';
      });
    }
  }

  Future<void> _onImage(CameraImage image) async {
    if (_detecting || _phase != _Phase.running) return;
    _detecting = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      if (!mounted || _phase != _Phase.running) return;
      _handleFaces(faces);
    } catch (_) {
      // frame yang gagal diproses dilewati saja
    } finally {
      _detecting = false;
    }
  }

  void _handleFaces(List<Face> faces) {
    if (faces.length != 1) {
      setState(() => _hint = faces.isEmpty
          ? 'Wajah tidak terlihat. Hadapkan wajah ke kamera.'
          : 'Hanya satu wajah yang boleh terlihat.');
      return;
    }

    final f = faces.first;
    final yaw = f.headEulerAngleY;
    final l = f.leftEyeOpenProbability;
    final r = f.rightEyeOpenProbability;

    if (!_challenge.completed) {
      final advanced = _challenge.update(yaw: yaw, leftEye: l, rightEye: r);
      setState(() {
        _hint = _challenge.completed
            ? 'Bagus! Sekarang hadap lurus ke kamera.'
            : (advanced ? 'Benar! ${_challenge.currentStep!.instruction}' : _challenge.currentStep!.instruction);
      });
      return;
    }

    // Semua gerakan selesai: tunggu wajah menghadap depan, lalu ambil foto.
    if (LivenessChallenge.isFrontal(yaw: yaw, leftEye: l, rightEye: r)) {
      _frontalFrames++;
      if (_frontalFrames >= 3) _captureAfterChallenge();
    } else {
      _frontalFrames = 0;
    }
  }

  Future<void> _captureAfterChallenge() async {
    if (_phase != _Phase.running) return;
    _phase = _Phase.capturing;
    _timeout?.cancel();
    final c = _controller;
    if (c == null) return;

    try {
      await _stopStream();
      final file = await c.takePicture();
      if (mounted) {
        setState(() {
          _shot = file;
          _phase = _Phase.captured;
          _hint = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _hint = 'Gagal mengambil foto. Coba lagi.';
        });
      }
    }
  }

  InputImage? _toInputImage(CameraImage image) {
    final camera = _camera;
    final controller = _controller;
    if (camera == null || controller == null) return null;

    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    } else if (Platform.isAndroid) {
      var compensation = _orientations[controller.value.deviceOrientation];
      if (compensation == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        compensation = (camera.sensorOrientation + compensation) % 360;
      } else {
        compensation = (camera.sensorOrientation - compensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(compensation);
    }
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  /* ----------------------- ambil foto manual (uji) ----------------------- */

  Future<void> _takeManual() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || c.value.isTakingPicture) return;
    try {
      final f = await c.takePicture();
      if (mounted) setState(() => _shot = f);
      if (mounted) setState(() => _phase = _Phase.captured);
    } on CameraException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Gagal mengambil foto. Coba lagi.')));
      }
    }
  }

  /* ----------------------------- kirim ke server ----------------------------- */

  void _retake() {
    setState(() {
      _shot = null;
      _phase = _Phase.idle;
      _hint = null;
    });
  }

  Future<void> _confirm() async {
    final shot = _shot;
    if (shot == null) return;
    setState(() => _submitting = true);

    final data = context.read<DataProvider>();
    try {
      final msg = await data.submitPresence(
        checkIn: widget.isCheckIn,
        photoPath: shot.path,
        lat: widget.latitude,
        lng: widget.longitude,
      );
      if (!mounted) return;
      await showInfoDialog(context, title: 'Presensi Berhasil', message: msg);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (e.statusCode == 409) data.loadToday();
      if (!mounted) return;
      await showInfoDialog(
        context,
        title: e.statusCode == 403 ? 'Presensi Ditolak' : 'Presensi Gagal',
        message: e.message,
        success: false,
      );
      if (mounted) _retake(); // ulangi dari awal (urutan gerakan diacak lagi)
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /* --------------------------------- tampilan --------------------------------- */

  Widget _circle() {
    const size = 300.0;
    final c = _controller;
    Widget child;

    if (_shot != null) {
      child = Image.file(File(_shot!.path), fit: BoxFit.cover, width: size, height: size);
    } else if (c != null && c.value.isInitialized) {
      final ps = c.value.previewSize!;
      child = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: ps.height, height: ps.width, child: CameraPreview(c)),
      );
    } else if (_initError != null) {
      child = Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.videocam_off_rounded, color: AppColors.brownMid, size: 40),
            const SizedBox(height: 10),
            Text(_initError!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            TextButton(onPressed: _initCamera, child: const Text('Coba lagi')),
          ],
        ),
      );
    } else {
      child = const Center(child: CircularProgressIndicator(color: AppColors.brown));
    }

    final running = _phase == _Phase.running;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(
          color: running ? AppColors.green : const Color(0xFFE9D8C6),
          width: running ? 4 : 3,
        ),
        boxShadow: const [BoxShadow(color: Color(0x33D9B99B), blurRadius: 40, spreadRadius: 8)],
      ),
      child: ClipOval(
        child: SizedBox(width: size, height: size, child: ColoredBox(color: AppColors.sand, child: child)),
      ),
    );
  }

  Widget _stepChips() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final s in _challenge.steps)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 5),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: s.done ? AppColors.greenSoft : AppColors.sand,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  s.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                  size: 16,
                  color: s.done ? AppColors.green : AppColors.brownMid,
                ),
                const SizedBox(width: 6),
                Text(s.shortLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: s.done ? AppColors.green : AppColors.brown,
                    )),
              ],
            ),
          ),
      ],
    );
  }

  String get _bannerText {
    if (_phase == _Phase.captured) {
      return 'Silakan periksa kembali foto Anda sebelum mengonfirmasi presensi.';
    }
    if (_hint != null) return _hint!;
    return AppConfig.requireLiveness
        ? 'Tekan "Mulai Verifikasi", lalu ikuti perintah: kedip, tengok kiri, dan tengok kanan. Lepas helm/masker.'
        : 'Lepas helm/masker, pastikan wajah terlihat jelas dan cahaya cukup.';
  }

  @override
  Widget build(BuildContext context) {
    final emp = context.watch<AuthProvider>().employee;
    final ready = _controller?.value.isInitialized ?? false;
    final running = _phase == _Phase.running || _phase == _Phase.capturing;
    final captured = _phase == _Phase.captured;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: _submitting ? null : () => Navigator.pop(context, false),
                ),
              ),
              Text(widget.isCheckIn ? 'Presensi Masuk' : 'Presensi Pulang',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('Arahkan wajah Anda ke dalam kotak',
                  style: TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 28),
              _circle(),
              if (AppConfig.requireLiveness && !captured) ...[
                const SizedBox(height: 18),
                _stepChips(),
              ],
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: running ? AppColors.greenSoft : const Color(0xFFF1F7FC),
                  border: Border.all(color: running ? const Color(0xFFBFE3CC) : const Color(0xFFCFE3F5)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(running ? Icons.face_retouching_natural : Icons.photo_camera_outlined,
                        color: running ? AppColors.green : AppColors.brownMid),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        _bannerText,
                        style: TextStyle(
                          color: running ? AppColors.brown : AppColors.muted,
                          fontSize: running ? 15 : 13,
                          fontWeight: running ? FontWeight.w800 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (captured)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          onPressed: _submitting ? null : _retake,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.brown,
                            side: const BorderSide(color: AppColors.brown, width: 1.4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          child: const Text('Ulangi Foto'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: PrimaryButton(label: 'Konfirmasi', loading: _submitting, onPressed: _confirm),
                    ),
                  ],
                )
              else if (running)
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _phase == _Phase.capturing ? null : _cancelChallenge,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.brown,
                      side: const BorderSide(color: AppColors.brown, width: 1.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    child: Text(_phase == _Phase.capturing ? 'Mengambil foto...' : 'Batal'),
                  ),
                )
              else
                PrimaryButton(
                  label: AppConfig.requireLiveness ? 'Mulai Verifikasi' : 'Ambil Foto',
                  icon: AppConfig.requireLiveness ? Icons.play_arrow_rounded : Icons.camera_alt_rounded,
                  onPressed: ready ? (AppConfig.requireLiveness ? _startChallenge : _takeManual) : null,
                ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const IconBox(Icons.person_rounded, size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(emp?.name ?? '-',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(emp?.position ?? '',
                              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    Text(hhmm(DateTime.now()), style: const TextStyle(color: AppColors.tan)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
