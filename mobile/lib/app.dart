import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'clinic/models.dart';
import 'clinic/store.dart';
import 'state/session.dart';
import 'ui/common.dart';
import 'ui/doctor/doctor_home.dart';
import 'ui/facility/pharmacy.dart';
import 'ui/facility/service_center.dart';
import 'ui/kit.dart';
import 'ui/patient/patient_home.dart';
import 'ui/phone_screen.dart';
import 'ui/profile_screen.dart';
import 'ui/theme.dart';

class MedicalApp extends StatelessWidget {
  const MedicalApp({super.key, required this.session, required this.store});
  final Session session;
  final ClinicStore store;

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: session,
      child: ClinicScope(
        store: store,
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
        builder: (context, child) => PhoneFrame(child: DemoBanner(child: child ?? const SizedBox.shrink())),
        home: const _Root(),
        ),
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
        if (!session.isDemo) return const PatientHome();
        return switch (session.role) {
          Role.patient => const PatientShell(),
          Role.doctor => const DoctorHome(),
          Role.pharmacy => const PharmacyHome(),
          Role.lab || Role.radiology => const ServiceCenterHome(),
        };
    }
  }
}
