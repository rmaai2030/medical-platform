import 'package:flutter/foundation.dart';

import '../data/api.dart';
import '../data/models.dart';

enum SessionStatus { loading, signedOut, needsProfile, ready, offline }

/// Decides which part of the app to show, from the login state and the account.
class Session extends ChangeNotifier {
  Session(this.api);

  final PlatformApi api;
  SessionStatus status = SessionStatus.loading;
  Me? me;
  ApiException? lastError;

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
      _set(me!.ownProfile == null ? SessionStatus.needsProfile : SessionStatus.ready);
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
