import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class ParseApi {
  static const Duration _requestTimeout = Duration(seconds: ParseConfig.requestTimeoutSeconds);
  static const String _cookieKey = 'parse_session_cookie';
  static const String _csrfKey = 'parse_csrf_token';
  static const String _tokenKey = 'parse_student_token';

  static Uri uri(String path) {
    final base = ParseConfig.apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) throw ApiException('آدرس اتصال به سرور تنظیم نشده است.');
    final suffix = path.replaceAll(RegExp(r'^/+'), '');
    final result = Uri.parse('$base/$suffix');
    if (!result.hasAuthority || !['https', 'http'].contains(result.scheme)) {
      throw ApiException('آدرس سرور معتبر نیست.');
    }
    return result;
  }

  static String _errorMessage(dynamic decoded, int statusCode) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] is String) return error['message'].toString();
      for (final key in ['message', 'detail', 'error']) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    return 'درخواست با خطای سرور مواجه شد (HTTP $statusCode).';
  }

  static Future<Map<String, String>> authHeaders({bool mutation = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final cookie = prefs.getString(_cookieKey);
    final csrf = prefs.getString(_csrfKey);
    final token = prefs.getString(_tokenKey);
    return <String, String>{
      'X-Parse-Platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      if (mutation && csrf != null && csrf.isNotEmpty) 'X-CSRF-Token': csrf,
    };
  }

  static Future<void> _captureSession(Map<String, String> headers) async {
    final prefs = await SharedPreferences.getInstance();
    final setCookie = headers.entries
        .where((entry) => entry.key.toLowerCase() == 'set-cookie')
        .map((entry) => entry.value)
        .join('; ');
    final match = RegExp(r'(parse_academy_session=[^;]+)').firstMatch(setCookie);
    if (match != null) await prefs.setString(_cookieKey, match.group(1)!);
  }

  static Map<String, dynamic> _decode(String body, int statusCode) {
    dynamic decoded = <String, dynamic>{};
    if (body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(body);
      } on FormatException {
        throw ApiException('پاسخ سرور قابل‌خواندن نیست (HTTP $statusCode).', statusCode);
      }
    }
    if (statusCode < 200 || statusCode >= 300 ||
        (decoded is Map && decoded['ok'] == false)) {
      throw ApiException(_errorMessage(decoded, statusCode), statusCode);
    }
    if (decoded is! Map) throw ApiException('ساختار پاسخ سرور معتبر نیست.', statusCode);
    return Map<String, dynamic>.from(decoded);
  }

  static Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final mutation = !['GET', 'HEAD', 'OPTIONS'].contains(method.toUpperCase());
      final request = http.Request(method, uri(path));
      request.headers.addAll(await authHeaders(mutation: mutation));
      if (data != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(data);
      }
      final response = await request.send().timeout(_requestTimeout);
      await _captureSession(response.headers);
      final body = await response.stream.bytesToString().timeout(_requestTimeout);
      return _decode(body, response.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('پاسخ سرور بیش از حد طول کشید. اتصال اینترنت را بررسی و دوباره تلاش کنید.');
    } catch (_) {
      throw ApiException('ارتباط با سرور پلاریس برقرار نشد. آدرس API یا اینترنت را بررسی کنید.');
    }
  }

  static Future<Map<String, dynamic>> uploadFile(
    String path, {
    required Uint8List bytes,
    required String filename,
    String fieldName = 'audio',
    Map<String, String>? fields,
  }) async {
    if (bytes.isEmpty) throw ApiException('فایل انتخاب‌شده خالی است.');
    try {
      final request = http.MultipartRequest('POST', uri(path));
      request.headers.addAll(await authHeaders(mutation: true));
      if (fields != null) request.fields.addAll(fields);
      request.files.add(http.MultipartFile.fromBytes(fieldName, bytes, filename: filename));
      final response = await request.send().timeout(_requestTimeout);
      await _captureSession(response.headers);
      final body = await response.stream.bytesToString().timeout(_requestTimeout);
      return _decode(body, response.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('زمان بارگذاری فایل تمام شد. دوباره تلاش کنید.');
    } catch (_) {
      throw ApiException('بارگذاری فایل به سرور انجام نشد.');
    }
  }

  static Future<Map<String, dynamic>> get(String path) => request('GET', path);
  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> data) =>
      request('POST', path, data: data);

  static Map<String, dynamic> dataMap(Map<String, dynamic> response) {
    final value = response['data'];
    return value is Map ? Map<String, dynamic>.from(value) : response;
  }

  static List<Map<String, dynamic>> dataList(Map<String, dynamic> response) {
    final value = response['data'] ?? response['rows'] ?? response['items'] ?? [];
    if (value is! List) return [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  static Future<Map<String, String>> mediaHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final cookie = prefs.getString(_cookieKey);
    final token = prefs.getString(_tokenKey);
    return <String, String>{
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
    };
  }

  static Future<void> saveSession({required String csrf}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_csrfKey, csrf);
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cookieKey);
    await prefs.remove(_csrfKey);
    await prefs.remove(_tokenKey);
  }

  static Future<bool> hasAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    return token != null && token.trim().isNotEmpty;
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<void> clearToken() => clearSession();
}
