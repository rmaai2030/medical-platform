import 'package:flutter/foundation.dart';

import '../clinic/models.dart';
import '../data/api.dart';
import '../data/demo_api.dart';
import '../data/models.dart';

enum SessionStatus { loading, signedOut, needsProfile, ready, offline }

/// Decides which part of the app to show, from the login state and the account.
class Session extends ChangeNotifier {
  Session(this.api);

  final PlatformApi api;
  SessionStatus status = SessionStatus.loading;
  Me? me;
  ApiException? lastError;

  /// The part of the app this account opens.
  Role get role => Role.values.firstWhere((r) => r.name == me?.role, orElse: () => Role.patient);

  bool get isDemo => api is DemoApi;

  void _set(SessionStatus s) {
    status = s;
    notifyListeners();
  }

  /// At app start: resume a saved login, if any.
  Future<void> start() async {
    _set(SessionStatus.loading);
    if (!await api.hasSession()) {
      _set(SessionStatus.signedOut);
      return;
    }
    await reload();
  }

  Future<void> reload() async {
    try {
      me = await api.me();
      lastError = null;
      // Doctors and facilities need no personal medical profile to start.
      final needsProfile = role == Role.patient && me!.ownProfile == null;
      _set(needsProfile ? SessionStatus.needsProfile : SessionStatus.ready);
    } on ApiException catch (e) {
      lastError = e;
      if (e.code == 'NETWORK') {
        _set(SessionStatus.offline);
      } else {
        await api.logout();
        me = null;
        _set(SessionStatus.signedOut);
      }
    }
  }

  Future<void> verify(String phone, String code) async {
    await api.verifyOtp(phone, code);
    await reload();
  }

  /// Demo only: open a ready-made account in one tap.
  Future<void> quickLogin(String phone) async {
    final demo = api;
    if (demo is! DemoApi) return;
    await demo.quickLogin(phone);
    await reload();
  }

  Future<void> createProfile(NewProfile profile) async {
    await api.createOwnProfile(profile);
    await reload();
  }

  Future<void> logout() async {
    await api.logout();
    me = null;
    _set(SessionStatus.signedOut);
  }
}
