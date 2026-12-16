import 'models.dart';

/// Everything the app asks of the server. Two implementations:
/// [HttpApi] talks to the real backend, [DemoApi] works offline on invented data.
abstract class PlatformApi {
  Future<OtpSent> requestOtp(String phone);

  /// Logs in (or signs up) and stores the tokens.
  Future<void> verifyOtp(String phone, String code);

  Future<bool> hasSession();
  Future<Me> me();
  Future<List<Governorate>> governorates();
  Future<PatientProfile> createOwnProfile(NewProfile profile);

  /// Ends the session on the server (best effort) and forgets the tokens.
  Future<void> logout();
}
