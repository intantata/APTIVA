import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalPhotoService {
  static String _key(String id) => 'profile_photo_$id';

  // salin foto hasil picker ke folder permanen app, lalu simpan path-nya
  static Future<File> save(String id, String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'profile_$id${p.extension(sourcePath)}');
    final saved = await File(sourcePath).copy(dest);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(id), saved.path);
    return saved;
  }

  static Future<File?> load(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(id));
    if (path == null) return null;
    final file = File(path);
    return await file.exists() ? file : null;
  }
}