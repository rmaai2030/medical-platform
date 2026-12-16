import 'dart:math';

import '../clinic/models.dart';
import '../clinic/store.dart';
import '../core/phone.dart';
import 'api.dart';
import 'models.dart';

/// Offline stand-in for the server, for trying every screen on a phone.
/// Accounts and medical data come from the shared [ClinicStore]; all invented,
/// and gone when the app closes.
class DemoApi implements PlatformApi {
  DemoApi({ClinicStore? store, Random? random, this.delay = const Duration(milliseconds: 400)})
      : store = store ?? ClinicStore(),
        _random = random ?? Random();

  final ClinicStore store;
  final Random _random;
  final Duration delay;
  String? _pendingPhone;
  String? _pendingCode;
  String? _loggedInPhone;

  Future<void> _wait() => Future<void>.delayed(delay);

  String _phoneOrThrow(String raw) {
    final p = normalizeEgyptianMobile(raw);
    if (p == null) {
      throw ApiException('INVALID_PHONE', 'رقم الموبايل غير صحيح. اكتب رقماً مصرياً مثل 01012345678', statusCode: 400);
    }
    return p;
  }

  Account _account() {
    final phone = _loggedInPhone;
    final acc = phone == null ? null : store.accountByPhone(phone);
    if (acc == null) throw ApiException('UNAUTHORIZED', 'سجّل الدخول أولاً', statusCode: 401);
    return acc;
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
    _signIn(p);
  }

  /// Demo only: one tap opens a ready-made account, without a code.
  Future<void> quickLogin(String phone) async {
    final p = _phoneOrThrow(phone);
    _signIn(p);
  }

  void _signIn(String phone) {
    if (store.accountByPhone(phone) == null) {
      final acc = Account(phone: phone, role: Role.patient, displayName: formatLocalPhone(phone));
      store.accounts.add(acc);
      store.claimRecordFor(acc);
      if (acc.patientId != null) {
        // The lab opened this record before they joined; it is theirs now.
        store.logAccess(acc.patientId!, 'صاحب الملف', 'أول دخول للتطبيق');
      }
    }
    _loggedInPhone = phone;
    store.remindTomorrow();
  }

  @override
  Future<bool> hasSession() async => _loggedInPhone != null;

  PatientProfile _profileOf(PatientRec p) => PatientProfile(
        id: p.id,
        patientCode: p.code,
        fullName: p.fullName,
        birthDate: '${p.birthDate.year}-${p.birthDate.month.toString().padLeft(2, '0')}-${p.birthDate.day.toString().padLeft(2, '0')}',
        gender: p.gender,
        relation: 'self',
      );

  @override
  Future<Me> me() async {
    await _wait();
    final acc = _account();
    final pid = acc.patientId;
    return Me(
      id: acc.phone,
      phone: acc.phone,
      roles: [acc.role.name],
      role: acc.role.name,
      displayName: acc.displayName,
      profiles: pid == null ? const [] : [_profileOf(store.patient(pid))],
    );
  }

  @override
  Future<List<Governorate>> governorates() async {
    await _wait();
    return [for (var i = 0; i < demoGovernorates.length; i++) Governorate(id: i + 1, nameAr: demoGovernorates[i])];
  }

  @override
  Future<PatientProfile> createOwnProfile(NewProfile profile) async {
    await _wait();
    final acc = _account();
    if (acc.patientId != null) {
      throw ApiException('PROFILE_EXISTS', 'لديك ملف طبي بالفعل', statusCode: 409);
    }
    final gov = profile.governorateId;
    final rec = store.createPatient(
      phone: acc.phone,
      fullName: profile.fullName.trim(),
      birthDate: DateTime.parse(profile.birthDate),
      gender: profile.gender,
      governorate: gov == null ? null : demoGovernorates[gov - 1],
    );
    acc.patientId = rec.id;
    return _profileOf(rec);
  }

  @override
  Future<void> logout() async {
    _loggedInPhone = null;
  }
}

const demoGovernorates = [
  'القاهرة', 'الجيزة', 'الإسكندرية', 'القليوبية', 'الدقهلية', 'الشرقية', 'الغربية', 'المنوفية', 'البحيرة',
  'كفر الشيخ', 'دمياط', 'بورسعيد', 'الإسماعيلية', 'السويس', 'الفيوم', 'بني سويف', 'المنيا', 'أسيوط',
  'سوهاج', 'قنا', 'الأقصر', 'أسوان', 'البحر الأحمر', 'الوادي الجديد', 'مطروح', 'شمال سيناء', 'جنوب سيناء',
];
