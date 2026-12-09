import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Error dari server (pesan sudah ramah pengguna, berbahasa Indonesia).
class ApiException implements Exception {
  final String message;
  final int? status;
  const ApiException(this.message, {this.status});
  @override
  String toString() => message;
}

/// Klien HTTP ke REST API PHP di XAMPP (folder htdocs/warung_dika_api).
///
/// Alamat bawaan:
///  - Emulator Android : http://10.0.2.2/warung_dika_api   (10.0.2.2 = localhost laptop)
///  - Windows / iOS sim: http://localhost/warung_dika_api
///  - HP asli          : http://IP-laptop/warung_dika_api  (atur di layar login › ikon server)
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static const _prefKey = 'server_url';
  static const _timeout = Duration(seconds: 12);

  /// Alamat bawaan bisa diisi saat build APK untuk HP asli, misal:
  ///   flutter build apk --dart-define=SERVER_URL=http://192.168.1.8/warung_dika_api
  static const _dariBuild = String.fromEnvironment('SERVER_URL');

  static String get alamatBawaan {
    if (_dariBuild.isNotEmpty) return _dariBuild;
    if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2/warung_dika_api';
    return 'http://localhost/warung_dika_api';
  }

  String _base = alamatBawaan;
  String get baseUrl => _base;

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    _base = sp.getString(_prefKey) ?? alamatBawaan;
  }

  Future<void> setBaseUrl(String url) async {
    var u = url.trim();
    if (u.isEmpty) u = alamatBawaan;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    _base = u;
    (await SharedPreferences.getInstance()).setString(_prefKey, u);
  }

  /// URL lengkap untuk file di server, misal foto "uploads/produk_1.jpg".
  String fileUrl(String path) => '$_base/$path';

  Uri _uri(String endpoint, [Map<String, Object?>? query]) {
    final q = <String, String>{
      for (final e in (query ?? const {}).entries)
        if (e.value != null) e.key: '${e.value}',
    };
    return Uri.parse('$_base/$endpoint').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<dynamic> get(String endpoint, [Map<String, Object?>? query]) =>
      _kirim(() => http.get(_uri(endpoint, query)));

  Future<dynamic> post(String endpoint, Object body, [Map<String, Object?>? query]) => _kirim(() => http.post(
        _uri(endpoint, query),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ));

  Future<dynamic> put(String endpoint, Object body, [Map<String, Object?>? query]) => _kirim(() => http.put(
        _uri(endpoint, query),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ));

  Future<dynamic> delete(String endpoint, [Map<String, Object?>? query]) =>
      _kirim(() => http.delete(_uri(endpoint, query)));

  /// Unggah file (multipart) — dipakai untuk foto produk.
  Future<dynamic> upload(String endpoint, String field, String filePath) => _kirim(() async {
        final req = http.MultipartRequest('POST', _uri(endpoint))
          ..files.add(await http.MultipartFile.fromPath(field, filePath));
        return http.Response.fromStream(await req.send());
      });

  Future<dynamic> _kirim(Future<http.Response> Function() kirim) async {
    final http.Response res;
    try {
      res = await kirim().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('Server tidak merespons. Pastikan XAMPP (Apache & MySQL) menyala.');
    } on SocketException {
      throw ApiException('Tidak bisa terhubung ke server $_base. Pastikan XAMPP menyala dan alamat server benar.');
    } on http.ClientException {
      throw ApiException('Tidak bisa terhubung ke server $_base.');
    }
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Balasan server tidak valid (HTTP ${res.statusCode}). Cek folder warung_dika_api di htdocs.',
          status: res.statusCode);
    }
    if (res.statusCode >= 400) {
      final pesan = data is Map && data['error'] != null ? '${data['error']}' : 'Terjadi kesalahan (HTTP ${res.statusCode})';
      throw ApiException(pesan, status: res.statusCode);
    }
    return data;
  }
}
