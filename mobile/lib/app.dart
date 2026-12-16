import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'state/session.dart';
import 'ui/common.dart';
import 'ui/home_screen.dart';
import 'ui/phone_screen.dart';
import 'ui/profile_screen.dart';
import 'ui/theme.dart';

class MedicalApp extends StatelessWidget {
  const MedicalApp({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: session,
      child: MaterialApp(
        title: 'منصة الرعاية الصحية',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // Arabic first, right to left. English comes in a later phase.
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => DemoBanner(child: child ?? const SizedBox.shrink()),
        home: const _Root(),
      ),
    );
  }
}

/// Shows the right screen for the current login state.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    switch (session.status) {
      case SessionStatus.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case SessionStatus.offline:
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off, size: 56),
                  const SizedBox(height: 12),
                  Text(session.lastError?.message ?? 'تعذّر الاتصال', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: session.reload, child: const Text('حاول مرة أخرى')),
                ],
              ),
            ),
          ),
        );
      case SessionStatus.signedOut:
        return const PhoneScreen();
      case SessionStatus.needsProfile:
        return const ProfileScreen();
      case SessionStatus.ready:
        return const HomeScreen();
    }
  }
}
