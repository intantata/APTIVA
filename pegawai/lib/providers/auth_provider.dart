import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models/models.dart';

class AuthProvider extends ChangeNotifier {
  AuthUser? user;
  bool initializing = true;

  bool get isLoggedIn => user != null;
  Employee? get employee => user?.employee;

  /// Dipanggil saat aplikasi dibuka: cek token tersimpan.
  Future<void> restore() async {
    await Future.wait([_restoreSession(), Future.delayed(const Duration(milliseconds: 1400))]);
    initializing = false;
    notifyListeners();
  }

  Future<void> _restoreSession() async {
    await ApiClient.instance.loadToken();
    if (!ApiClient.instance.hasToken) return;
    try {
      final res = await ApiClient.instance.get('/me');
      final u = AuthUser.fromJson(Map<String, dynamic>.from(res['data']));
      user = u.role == 'admin' ? null : u;
    } on ApiException catch (e) {
      user = null;
      if (e.statusCode == 401) await ApiClient.instance.clearToken();
    }
  }

  Future<void> login(String employeeNumber, String password) async {
    final res = await ApiClient.instance.post('/login', data: {
      'employee_number': employeeNumber.trim(),
      'password': password,
    });
    final data = Map<String, dynamic>.from(res['data']);
    final u = AuthUser.fromJson(Map<String, dynamic>.from(data['user']));

    if (u.role == 'admin') {
      throw ApiException('Akun admin tidak dapat dipakai di aplikasi pegawai. Gunakan web admin.');
    }

    await ApiClient.instance.saveToken(data['token'].toString());
    user = u;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await ApiClient.instance.post('/logout');
    } catch (_) {}
    await forceLogout();
  }

  Future<void> forceLogout() async {
    await ApiClient.instance.clearToken();
    user = null;
    notifyListeners();
  }

  /// Ubah nama / telepon / foto profil sendiri.
  Future<void> updateProfile({String? name, String? phone, File? photo}) async {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (photo != null) {
      map['photo'] = await MultipartFile.fromFile(photo.path, filename: 'profile.jpg');
    }
    final res = await ApiClient.instance.post('/me', data: FormData.fromMap(map));
    user = AuthUser.fromJson(Map<String, dynamic>.from(res['data']));
    notifyListeners();
  }
}
