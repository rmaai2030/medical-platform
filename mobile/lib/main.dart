import 'package:flutter/material.dart';

import 'app.dart';
import 'core/config.dart';
import 'data/api.dart';
import 'data/demo_api.dart';
import 'data/http_api.dart';
import 'data/token_store.dart';
import 'state/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final PlatformApi api = AppConfig.demo
      ? DemoApi()
      : HttpApi(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore());
  final session = Session(api)..start();
  runApp(MedicalApp(session: session));
}
