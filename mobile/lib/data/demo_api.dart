import 'dart:math';

import '../core/phone.dart';
import 'api.dart';
import 'models.dart';

/// Offline stand-in for the server, for trying the screens on a phone.
/// Everything here is invented and disappears when the app closes.
class DemoApi implements PlatformApi {
  DemoApi({Random? random, this.delay = const Duration(milliseconds: 500)}) : _random = random ?? Random();

  final Random _random;
  final Duration delay;
  final Map<String, List<PatientProfile>> _profilesByPhone = {};
  String? _pendingPhone;
  String? _pendingCode;
  String? _loggedInPhone;

  static const _alphabet = '23456789ABCDEFGHJKMNPQRSTVWXYZ';

  Future<void> _wait() => Future<void>.delayed(delay);

  String _phoneOrThrow(String raw) {
    final p = normalizeEgyptianMobile(raw);
    if (p == null) {
      throw ApiException('INVALID_PHONE', 'رقم الموبايل غير صحيح. اكتب رقماً مصرياً مثل 01012345678', statusCode: 400);
    }
    return p;
  }

  @override
  Future<OtpSent> requestOtp(String phone) async {
    await _wait();
    _pendingPhone = _phoneOrThrow(phone);
    _pendingCode = List.generate(6, (_) => _random.nextInt(10)).join();
    return OtpSent(expiresInSeconds: 300, resendAfterSeconds: 30, demoCode: _pendingCode);
  }

  @override
  Future<void> verifyOtp(String phone, String code) async {
    await _wait();
    final p = _phoneOrThrow(phone);
    if (p != _pendingPhone || _pendingCode == null) {
      throw ApiException('OTP_EXPIRED', 'انتهت صلاحية الرمز. اطلب رمزاً جديداً', statusCode: 400);
    }
    if (code != _pendingCode) {
      throw ApiException('OTP_INVALID', 'الرمز غير صحيح', statusCode: 400);
    }
    _pendingCode = null;
    _loggedInPhone = p;
  }

  @override
  Future<bool> hasSession() async => _loggedInPhone != null;

  @override
  Future<Me> me() async {
    await _wait();
    final phone = _loggedInPhone;
    if (phone == null) throw ApiException('UNAUTHORIZED', 'سجّل الدخول أولاً', statusCode: 401);
    return Me(id: 'demo-user', phone: phone, roles: const ['patient'], profiles: List.of(_profilesByPhone[phone] ?? const []));
  }

  @override
  Future<List<Governorate>> governorates() async {
    await _wait();
    return [for (var i = 0; i < demoGovernorates.length; i++) Governorate(id: i + 1, nameAr: demoGovernorates[i])];
  }

  @override
  Future<PatientProfile> createOwnProfile(NewProfile profile) async {
    await _wait();
    final phone = _loggedInPhone;
    if (phone == null) throw ApiException('UNAUTHORIZED', 'سجّل الدخول أولاً', statusCode: 401);
    final existing = _profilesByPhone[phone] ?? [];
    if (existing.any((p) => p.relation == 'self')) {
      throw ApiException('PROFILE_EXISTS', 'لديك ملف طبي بالفعل', statusCode: 409);
    }
    final created = PatientProfile(
      id: 'demo-${existing.length + 1}',
      patientCode: _patientCode(),
      fullName: profile.fullName.trim(),
      birthDate: profile.birthDate,
      gender: profile.gender,
      governorateId: profile.governorateId,
      relation: 'self',
    );
    _profilesByPhone[phone] = [...existing, created];
    return created;
  }

  @override
  Future<void> logout() async {
    _loggedInPhone = null;
  }

  /// Same format and check character as the server's Patient ID.
  String _patientCode() {
    final body = List.generate(7, (_) => _alphabet[_random.nextInt(_alphabet.length)]).join();
    var sum = 0;
    for (var i = 0; i < body.length; i++) {
      sum += _alphabet.indexOf(body[i]) * (i + 2);
    }
    final full = body + _alphabet[sum % _alphabet.length];
    return 'EG-${full.substring(0, 4)}-${full.substring(4)}';
  }
}

const demoGovernorates = [
  'القاهرة', 'الجيزة', 'الإسكندرية', 'القليوبية', 'الدقهلية', 'الشرقية', 'الغربية', 'المنوفية', 'البحيرة',
  'كفر الشيخ', 'دمياط', 'بورسعيد', 'الإسماعيلية', 'السويس', 'الفيوم', 'بني سويف', 'المنيا', 'أسيوط',
  'سوهاج', 'قنا', 'الأقصر', 'أسوان', 'البحر الأحمر', 'الوادي الجديد', 'مطروح', 'شمال سيناء', 'جنوب سيناء',
];
