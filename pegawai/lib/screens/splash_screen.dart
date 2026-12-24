import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  Widget _ring(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x22FFFFFF), width: 36),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.splash,
      body: Stack(
        children: [
          Positioned(top: -40, right: -90, child: _ring(260)),
          Positioned(bottom: -80, left: -90, child: _ring(260)),
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 230),
                SizedBox(height: 36),
                Text(
                  'SMART ATTENDANCE',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3,
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'SECURE ACCESS',
                  style: TextStyle(color: AppColors.tan, letterSpacing: 3, fontSize: 13),
                ),
                SizedBox(height: 60),
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ],
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 28,
            child: Text(
              'APARTMENT EMPLOYEE APPLICATION',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.tan, letterSpacing: 2, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}
