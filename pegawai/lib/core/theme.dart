import 'package:flutter/material.dart';

/// Ikon scan presensi (navigasi bawah, Beranda, dan kamera). Ganti di sini untuk mengubahnya di semua tempat.
const IconData kScanIcon = Icons.center_focus_strong_rounded;

class AppColors {
  static const bg = Color(0xFFFBF5EE);
  static const brown = Color(0xFF3E2A1F);
  static const brownMid = Color(0xFF7A5646);
  static const sand = Color(0xFFF5E6D3);
  static const tan = Color(0xFFD9B99B);
  static const line = Color(0xFFF1E3D0);
  static const green = Color(0xFF3F7D5A);
  static const greenSoft = Color(0xFFE3F1E8);
  static const red = Color(0xFFC0392B);
  static const text = Color(0xFF3E2A1F);
  static const muted = Color(0xFF8A6A58);
  static const hint = Color(0xFFB59A88);
  static const splash = Color(0xFF8B7B72);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brown,
      primary: AppColors.brown,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.brown,
    ),
  );
}

InputDecoration aptivaInput({required String hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c, width: 1.2),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.hint, fontSize: 15),
    prefixIcon: icon == null ? null : Icon(icon, color: AppColors.brownMid),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    enabledBorder: border(AppColors.line),
    focusedBorder: border(AppColors.brownMid),
    errorBorder: border(AppColors.red),
    focusedErrorBorder: border(AppColors.red),
  );
}
