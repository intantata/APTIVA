import 'dart:math';

/// Arah tengok. ML Kit: sudut Y positif = wajah menoleh ke sisi KANAN gambar kamera (tidak dicerminkan),
/// artinya pengguna menoleh ke KIRI-nya sendiri. Kalau saat dites arahnya terbalik, ubah nilai ini jadi false.
const bool kLeftIsPositive = true;

const double kTurnAngle = 20; // derajat minimal untuk dianggap menengok
const double kFrontalAngle = 12; // derajat maksimal untuk dianggap menghadap depan
const double kEyeOpen = 0.6;
const double kEyeClosed = 0.25;

enum StepType { blink, turnLeft, turnRight }

class LivenessStep {
  final StepType type;
  bool done = false;
  LivenessStep(this.type);

  String get instruction {
    switch (type) {
      case StepType.blink:
        return 'Kedipkan mata Anda';
      case StepType.turnLeft:
        return 'Tengok ke kiri';
      case StepType.turnRight:
        return 'Tengok ke kanan';
    }
  }

  String get shortLabel {
    switch (type) {
      case StepType.blink:
        return 'Kedip';
      case StepType.turnLeft:
        return 'Kiri';
      case StepType.turnRight:
        return 'Kanan';
    }
  }
}

/// Tantangan gerakan: kanan -> kiri -> kedip (bisa diacak lewat AppConfig.randomizeLiveness).
class LivenessChallenge {
  final List<LivenessStep> steps;
  int current = 0;

  bool _sawOpen = false;
  bool _sawClosed = false;
  int _holdFrames = 0;

  LivenessChallenge({bool randomize = false, Random? random}) : steps = _build(randomize, random);

  static List<LivenessStep> _build(bool randomize, Random? random) {
    final types = [StepType.turnRight, StepType.turnLeft, StepType.blink];
    if (randomize) types.shuffle(random);
    return types.map(LivenessStep.new).toList();
  }

  bool get completed => current >= steps.length;
  LivenessStep? get currentStep => completed ? null : steps[current];

  /// Beri data satu frame. Mengembalikan true bila langkah saat ini baru saja selesai.
  bool update({double? yaw, double? leftEye, double? rightEye}) {
    final step = currentStep;
    if (step == null) return false;

    switch (step.type) {
      case StepType.blink:
        if (leftEye == null || rightEye == null) return false;
        final eyes = min(leftEye, rightEye);
        if (eyes > kEyeOpen) {
          if (_sawClosed) return _finish(); // buka -> tutup -> buka lagi = satu kedipan
          _sawOpen = true;
        } else if (eyes < kEyeClosed && _sawOpen) {
          _sawClosed = true;
        }
        return false;

      case StepType.turnLeft:
      case StepType.turnRight:
        if (yaw == null) return false;
        final wantLeft = step.type == StepType.turnLeft;
        final target = (wantLeft == kLeftIsPositive) ? yaw : -yaw;
        if (target > kTurnAngle) {
          _holdFrames++;
          if (_holdFrames >= 3) return _finish(); // tahan beberapa frame agar bukan sekadar goyangan
        } else {
          _holdFrames = 0;
        }
        return false;
    }
  }

  bool _finish() {
    steps[current].done = true;
    current++;
    _sawOpen = false;
    _sawClosed = false;
    _holdFrames = 0;
    return true;
  }

  /// Menghadap depan dengan mata terbuka (dipakai untuk mengambil foto akhir).
  static bool isFrontal({double? yaw, double? leftEye, double? rightEye}) {
    if (yaw == null || yaw.abs() > kFrontalAngle) return false;
    if (leftEye != null && leftEye < kEyeOpen) return false;
    if (rightEye != null && rightEye < kEyeOpen) return false;
    return true;
  }
}
