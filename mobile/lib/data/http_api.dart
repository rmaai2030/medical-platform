import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api.dart';
import 'models.dart';
import 'token_store.dart';

class HttpApi implements PlatformApi {
  HttpApi({required String baseUrl, required TokenStore tokens, http.Client? client})
      : _base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl,
        _tokens = tokens,
        _client = client ?? http.Client();

  final String _base;
  final TokenStore _tokens;
  final http.Client _client;
  static const _timeout = Duration(seconds: 20);

  Uri _uri(String path) => Uri.parse('$_base/api/v1$path');

  Future<dynamic> _send(String method, String path, {Object? body, bool auth = true, bool retried = false}) async {
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (auth) {
      final t = await _tokens.read();
      if (t == null) throw ApiException('UNAUTHORIZED', 'سجّل الدخول أولاً', statusCode: 401);
      headers['Authorization'] = 'Bearer ${t.accessToken}';
    }

    http.Response res;
    try {
      final req = http.Request(method, _uri(path))..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await _client.send(req).timeout(_timeout));
    } on TimeoutException {
      throw ApiException.network();
    } on http.ClientException {
      throw ApiException.network();
    } catch (_) {
      throw ApiException.network();
    }

    // Access tokens live 15 minutes: refresh once and repeat the request.
    if (res.statusCode == 401 && auth && !retried && await _refresh()) {
      return _send(method, path, body: body, auth: auth, retried: true);
    }

    final text = utf8.decode(res.bodyBytes);
    final decoded = text.isEmpty ? null : jsonDecode(text);
    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;

    if (decoded is Map<String, dynamic>) {
      throw ApiException(
        (decoded['code'] as String?) ?? 'ERROR',
        (decoded['message'] is String) ? decoded['message'] as String : 'حدث خطأ. حاول مرة أخرى',
        statusCode: res.statusCode,
        details: (decoded['details'] is Map<String, dynamic>) ? decoded['details'] as Map<String, dynamic> : const {},
      );
    }
    throw ApiException('ERROR', 'حدث خطأ. حاول مرة أخرى', statusCode: res.statusCode);
  }

  Future<bool> _refresh() async {
    final t = await _tokens.read();
    if (t == null) return false;
    try {
      final r = await _send('POST', '/auth/refresh', body: {'refreshToken': t.refreshToken}, auth: false) as Map<String, dynamic>;
      await _tokens.save(Tokens(accessToken: r['accessToken'] as String, refreshToken: r['refreshToken'] as String));
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) await _tokens.clear();
      return false;
    }
  }

  @override
  Future<OtpSent> requestOtp(String phone) async {
    final r = await _send('POST', '/auth/otp/request', body: {'phone': phone}, auth: false) as Map<String, dynamic>;
    return OtpSent(expiresInSeconds: r['expiresInSeconds'] as int, resendAfterSeconds: r['resendAfterSeconds'] as int);
  }

  @override
  Future<void> verifyOtp(String phone, String code) async {
    final r = await _send('POST', '/auth/otp/verify', body: {'phone': phone, 'code': code}, auth: false) as Map<String, dynamic>;
    await _tokens.save(Tokens(accessToken: r['accessToken'] as String, refreshToken: r['refreshToken'] as String));
  }

  @override
  Future<bool> hasSession() async => (await _tokens.read()) != null;

  @override
  Future<Me> me() async => Me.fromJson(await _send('GET', '/me') as Map<String, dynamic>);

  @override
  Future<List<Governorate>> governorates() async {
    final list = await _send('GET', '/reference/governorates', auth: false) as List;
    return list.map((e) => Governorate.fromJson(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<PatientProfile> createOwnProfile(NewProfile profile) async {
    final r = await _send('POST', '/patients/me', body: profile.toJson()) as Map<String, dynamic>;
    return PatientProfile.fromJson(r);
  }

  @override
  Future<void> logout() async {
    try {
      await _send('POST', '/auth/logout');
    } on ApiException {
      // The tokens are forgotten below either way.
    }
    await _tokens.clear();
  }
}
