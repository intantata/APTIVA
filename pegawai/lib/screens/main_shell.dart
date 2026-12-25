import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/presence_flow.dart';
import '../core/theme.dart';
import '../providers/data_provider.dart';
import 'home_screen.dart';
import 'leave_screen.dart';
import 'profile_screen.dart';
import 'schedule_screen.dart';

/// 0 Beranda, 1 Jadwal, 2 Presensi, 3 Cuti, 4 Profil. Layar lain bisa mengubah nilainya untuk pindah tab.
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  void initState() {
    super.initState();
    shellTab.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DataProvider>().loadAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: shellTab,
      builder: (context, index, _) {
        return Scaffold(
          body: IndexedStack(
            index: index,
            children: const [
              HomeScreen(),
              ScheduleScreen(),
              SizedBox.shrink(), // tab Presensi tidak dipakai: ikon wajah langsung membuka kamera
              LeaveScreen(),
              ProfileScreen(),
            ],
          ),
          bottomNavigationBar: _BottomBar(index: index),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  const _BottomBar({required this.index});

  Widget _item(int i, IconData icon, String label) {
    final selected = index == i;
    final color = selected ? AppColors.brown : const Color(0xFFD0A98A);
    return Expanded(
      child: InkWell(
        onTap: () => shellTab.value = i,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final centerSelected = index == 2;

    return SizedBox(
      height: 104 + bottom,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 78 + bottom,
            child: Container(
              padding: EdgeInsets.only(bottom: bottom),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(color: Color(0x1A3E2A1F), blurRadius: 18, offset: Offset(0, -4)),
                ],
              ),
              child: Row(
                children: [
                  _item(0, Icons.home_rounded, 'Beranda'),
                  _item(1, Icons.calendar_month_rounded, 'Jadwal'),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => startPresence(context),
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            'Presensi',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.brown,
                              fontWeight: centerSelected ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                  _item(3, Icons.event_note_rounded, 'Cuti'),
                  _item(4, Icons.person_outline_rounded, 'Profil'),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: () => startPresence(context),
                child: Container(
                  width: 76,
                  height: 76,
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x293E2A1F), blurRadius: 14, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Container(
                    decoration: const BoxDecoration(color: AppColors.brown, shape: BoxShape.circle),
                    child: const Icon(kScanIcon, color: Colors.white, size: 34),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
