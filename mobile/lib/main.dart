import 'package:flutter/material.dart';

import 'app.dart';
import 'clinic/store.dart';
import 'core/config.dart';
import 'data/api.dart';
import 'data/demo_api.dart';
import 'data/http_api.dart';
import 'data/token_store.dart';
import 'state/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ClinicStore();
  final PlatformApi api = AppConfig.demo
      ? DemoApi(store: store)
      : HttpApi(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore());
  final session = Session(api)..start();
  runApp(MedicalApp(session: session, store: store));
}
