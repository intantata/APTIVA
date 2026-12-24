import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/data_provider.dart';
import '../services/local_photo_service.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _busy = false;
  File? _photo; // foto profil yang disimpan lokal di HP

  @override
  void initState() {
    super.initState();
    final emp = context.read<AuthProvider>().employee;
    if (emp != null) {
      LocalPhotoService.load(emp.number).then((f) {
        if (mounted) setState(() => _photo = f);
      });
    }
  }

  Future<void> _run(Future<void> Function() job, String okMessage) async {
    setState(() => _busy = true);
    try {
      await job();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMessage)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        await showInfoDialog(context, title: 'Gagal', message: e.message, success: false);
      }
    } catch (e) {
      debugPrint('ERROR _run: $e');
      if (mounted) {
        await showInfoDialog(context, title: 'Gagal', message: e.toString(), success: false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil dari kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    debugPrint('PICKED: ${picked.path}');
    final emp = context.read<AuthProvider>().employee;
    if (emp == null) {
      debugPrint('EMP NULL');
      return;
    }

    // Simpan lokal di HP, tidak dikirim ke server
    await _run(() async {
      final saved = await LocalPhotoService.save(emp.number, picked.path);
      debugPrint('SAVED: ${saved.path}, exists: ${await saved.exists()}');
      await FileImage(saved).evict(); // paksa refresh karena nama file sama
      if (mounted) setState(() => _photo = saved);
    }, 'Foto profil diperbarui.');
  }

  Future<void> _editInfo(Employee emp) async {
    final name = TextEditingController(text: emp.name);
    final phone = TextEditingController(text: emp.phone ?? '');

    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(22, 22, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ubah Informasi Pribadi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(controller: name, decoration: aptivaInput(hint: 'Nama lengkap', icon: Icons.person_outline)),
            const SizedBox(height: 12),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: aptivaInput(hint: 'Nomor telepon', icon: Icons.phone_outlined),
            ),
            const SizedBox(height: 18),
            PrimaryButton(label: 'Simpan', onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );

    final newName = name.text.trim();
    final newPhone = phone.text.trim();
    name.dispose();
    phone.dispose();

    if (save != true || !mounted) return;
    if (newName.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Nama tidak boleh kosong.')));
      return;
    }

    await _run(
      () => context.read<AuthProvider>().updateProfile(name: newName, phone: newPhone),
      'Data profil diperbarui.',
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Keluar dari aplikasi?'),
        content: const Text('Anda harus login ulang untuk menggunakan aplikasi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    context.read<DataProvider>().clear();
    await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final emp = auth.employee;
    if (emp == null) {
      return const SafeArea(child: Center(child: Text('Data pegawai tidak tersedia.')));
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Profil Pegawai', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _busy ? null : () => _editInfo(emp),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _header(emp),
          const SizedBox(height: 16),
          _section(
            icon: Icons.person_outline_rounded,
            title: 'Informasi Pribadi',
            subtitle: 'Nama dan nomor telepon dapat diubah',
            rows: [
              _Row(Icons.badge_outlined, 'Nama lengkap', emp.name),
              _Row(Icons.mail_outline_rounded, 'Email kantor', emp.email ?? auth.user?.email ?? '-'),
              _Row(Icons.phone_outlined, 'Nomor telepon', (emp.phone ?? '').isEmpty ? '-' : emp.phone!),
            ],
          ),
          const SizedBox(height: 16),
          _section(
            icon: Icons.apartment_rounded,
            title: 'Informasi Pekerjaan',
            subtitle: 'Informasi pekerjaan yang dikelola kantor',
            rows: [
              _Row(Icons.business_outlined, 'Unit kerja', emp.department),
              _Row(Icons.work_outline_rounded, 'Jabatan', emp.position),
              _Row(Icons.fingerprint_rounded, 'ID pegawai', emp.number, locked: true),
            ],
          ),
          const SizedBox(height: 16),
          _security(emp),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _logout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari aplikasi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red,
                side: const BorderSide(color: Color(0xFFE8B4AC), width: 1.4),
                backgroundColor: const Color(0xFFFFF7F5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text('APTIVA • Sistem Informasi Kehadiran\nVersi 1.0.0',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.tan, fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _header(Employee emp) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3E2A1F), Color(0xFF7A5646)],
        ),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: ClipOval(child: SizedBox(width: 96, height: 96, child: _avatarImage(emp))),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: GestureDetector(
                  onTap: _busy ? null : _changePhoto,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.brown,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: _busy
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(emp.name,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(emp.position, style: const TextStyle(color: AppColors.sand, fontSize: 13)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0x33FFFFFF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFFBFE3CC), size: 16),
                const SizedBox(width: 6),
                Text('ID ${emp.number}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy ? null : _changePhoto,
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: const Text('Ubah foto profil'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0x88FFFFFF)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarImage(Employee emp) {
    final fallback = Container(
      color: AppColors.sand,
      child: const Icon(Icons.person_rounded, color: AppColors.brownMid, size: 50),
    );
    if (_photo != null) {
      return Image.file(
        _photo!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return fallback;
  }

  Widget _section({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<_Row> rows,
  }) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBox(icon, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.line),
            rows[i],
          ],
        ],
      ),
    );
  }

  Widget _security(Employee emp) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              IconBox(Icons.shield_outlined, size: 52),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Keamanan Akun', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    SizedBox(height: 2),
                    Text('Status akun aplikasi', style: TextStyle(color: AppColors.muted, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _statusRow(
            icon: Icons.verified_user_outlined,
            title: emp.status == 'active' ? 'Akun aktif' : 'Akun nonaktif',
            sub: 'Nama, foto, dan nomor telepon dapat diperbarui',
            badge: emp.status == 'active' ? 'AKTIF' : 'NONAKTIF',
            ok: emp.status == 'active',
          ),
          const SizedBox(height: 10),
          _statusRow(
            icon: Icons.face_retouching_natural,
            title: emp.faceRegistered ? 'Wajah terdaftar' : 'Wajah belum terdaftar',
            sub: emp.faceRegistered
                ? 'Presensi memakai verifikasi wajah'
                : 'Hubungi admin untuk mendaftarkan wajah Anda',
            badge: emp.faceRegistered ? 'OK' : 'BELUM',
            ok: emp.faceRegistered,
          ),
        ],
      ),
    );
  }

  Widget _statusRow({
    required IconData icon,
    required String title,
    required String sub,
    required String badge,
    required bool ok,
  }) {
    final color = ok ? AppColors.green : AppColors.red;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFF1F8F3) : const Color(0xFFFFF4F2),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: ok ? AppColors.greenSoft : const Color(0xFFFBE3DE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: ok ? AppColors.greenSoft : const Color(0xFFFBE3DE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(badge,
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 10)),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool locked;
  const _Row(this.icon, this.label, this.value, {this.locked = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: AppColors.brownMid, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ],
            ),
          ),
          if (locked) const Icon(Icons.lock_outline_rounded, color: AppColors.tan, size: 18),
        ],
      ),
    );
  }
}