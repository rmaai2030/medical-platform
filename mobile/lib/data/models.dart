/// Error from the server, or a local one with the same shape.
/// [message] is Arabic and safe to show as-is.
class ApiException implements Exception {
  ApiException(this.code, this.message, {this.statusCode = 0, this.details = const {}});

  final String code;
  final String message;
  final int statusCode;
  final Map<String, dynamic> details;

  factory ApiException.network() =>
      ApiException('NETWORK', 'تعذّر الاتصال بالخادم. تأكد من الإنترنت وحاول مرة أخرى');

  @override
  String toString() => 'ApiException($code, $statusCode)';
}

class OtpSent {
  const OtpSent({required this.expiresInSeconds, required this.resendAfterSeconds, this.demoCode});
  final int expiresInSeconds;
  final int resendAfterSeconds;

  /// Only in demo mode: the code to type, since no SMS is sent.
  final String? demoCode;
}

class Tokens {
  const Tokens({required this.accessToken, required this.refreshToken});
  final String accessToken;
  final String refreshToken;
}

class Governorate {
  const Governorate({required this.id, required this.nameAr});
  final int id;
  final String nameAr;

  factory Governorate.fromJson(Map<String, dynamic> j) => Governorate(id: j['id'] as int, nameAr: j['nameAr'] as String);
}

class PatientProfile {
  const PatientProfile({
    required this.id,
    required this.patientCode,
    required this.fullName,
    required this.birthDate,
    required this.gender,
    required this.relation,
    this.governorateId,
  });

  final String id;
  final String patientCode;
  final String fullName;
  final String birthDate;
  final String gender;
  final String relation;
  final int? governorateId;

  factory PatientProfile.fromJson(Map<String, dynamic> j) => PatientProfile(
        id: j['id'] as String,
        patientCode: j['patientCode'] as String,
        fullName: j['fullName'] as String,
        birthDate: j['birthDate'] as String,
        gender: j['gender'] as String,
        relation: j['relation'] as String,
        governorateId: j['governorateId'] as int?,
      );
}

class Me {
  const Me({required this.id, required this.phone, required this.roles, required this.profiles, this.role = 'patient', this.displayName});
  final String id;
  final String phone;
  final List<String> roles;
  final List<PatientProfile> profiles;

  /// Which part of the app to open: patient, doctor, pharmacy, lab or radiology.
  final String role;
  final String? displayName;

  PatientProfile? get ownProfile {
    for (final p in profiles) {
      if (p.relation == 'self') return p;
    }
    return null;
  }

  factory Me.fromJson(Map<String, dynamic> j) => Me(
        id: j['id'] as String,
        phone: j['phone'] as String,
        roles: (j['roles'] as List).cast<String>(),
        profiles: (j['profiles'] as List).map((e) => PatientProfile.fromJson(e as Map<String, dynamic>)).toList(),
        role: (j['roles'] as List).contains('doctor') ? 'doctor' : 'patient',
      );
}

class NewProfile {
  const NewProfile({required this.fullName, required this.birthDate, required this.gender, this.governorateId});
  final String fullName;
  final String birthDate; // YYYY-MM-DD
  final String gender; // male | female
  final int? governorateId;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'birthDate': birthDate,
        'gender': gender,
        if (governorateId != null) 'governorateId': governorateId,
      };
}
