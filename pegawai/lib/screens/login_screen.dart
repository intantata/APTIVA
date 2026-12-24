import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_id.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'ID pegawai dan kata sandi wajib diisi.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_id.text, _pass.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(child: AppLogo(size: 190)),
                const SizedBox(height: 36),
                const Center(
                  child: Text('Selamat Datang',
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 10),
                const Center(
                  child: Text('Masuk menggunakan ID pegawai kamu',
                      style: TextStyle(color: AppColors.muted)),
                ),
                const SizedBox(height: 30),
                _label('ID Pegawai'),
                TextField(
                  controller: _id,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: aptivaInput(hint: 'Masukkan ID pegawai', icon: Icons.badge_outlined),
                ),
                const SizedBox(height: 14),
                _label('Kata Sandi'),
                TextField(
                  controller: _pass,
                  obscureText: _hide,
                  onSubmitted: (_) => _submit(),
                  decoration: aptivaInput(
                    hint: 'Masukkan kata sandi',
                    icon: Icons.lock_outline_rounded,
                    suffix: IconButton(
                      icon: Icon(
                        _hide ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.brownMid,
                      ),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(_error!, style: const TextStyle(color: AppColors.red, fontSize: 13)),
                ],
                const SizedBox(height: 24),
                PrimaryButton(label: 'Masuk', loading: _busy, onPressed: _submit),
                const SizedBox(height: 24),
                const Center(
                  child: Text('APTIVA • Smart Attendance, Secure Access',
                      style: TextStyle(color: AppColors.muted, fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
