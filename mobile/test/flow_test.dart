import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medical_app/app.dart';
import 'package:medical_app/clinic/store.dart';
import 'package:medical_app/data/demo_api.dart';
import 'package:medical_app/state/session.dart';

Future<Session> _startApp(WidgetTester tester) async {
  final store = ClinicStore();
  final session = Session(DemoApi(store: store, delay: Duration.zero));
  await session.start();
  await tester.pumpWidget(MedicalApp(session: session, store: store));
  await tester.pumpAndSettle();
  return session;
}

/// Disposes the screens so no countdown timer is left running after a test.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _loginToOtp(WidgetTester tester, String phone) async {
  await tester.enterText(find.byKey(const Key('phone-field')), phone);
  await tester.tap(find.byKey(const Key('send-otp')));
  await tester.pumpAndSettle();
}

String _demoCode(WidgetTester tester) {
  final text = tester.widget<Text>(find.byKey(const Key('demo-code'))).data!;
  return RegExp(r'\d{6}').firstMatch(text)!.group(0)!;
}

void main() {
  testWidgets('rejects an invalid number before calling the server', (tester) async {
    await _startApp(tester);
    await _loginToOtp(tester, '0123');
    expect(find.byKey(const Key('error-text')), findsOneWidget);
    expect(find.byKey(const Key('otp-field')), findsNothing);
    await _close(tester);
  });

  testWidgets('shows the server message for a wrong code and lets the person retry', (tester) async {
    await _startApp(tester);
    await _loginToOtp(tester, '01012345678');
    final right = _demoCode(tester);
    final wrong = right == '000000' ? '111111' : '000000';

    await tester.enterText(find.byKey(const Key('otp-field')), wrong);
    await tester.pumpAndSettle();
    expect(find.text('الرمز غير صحيح'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('otp-field')), right);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('name-field')), findsOneWidget);
    await _close(tester);
  });

  testWidgets('full first-time flow: phone, code, profile, home with Patient ID, logout', (tester) async {
    final session = await _startApp(tester);
    expect(find.text('أهلاً بك'), findsOneWidget);

    await _loginToOtp(tester, '٠١٠١٢٣٤٥٦٧٨');
    await tester.enterText(find.byKey(const Key('otp-field')), _demoCode(tester));
    await tester.pumpAndSettle();
    expect(session.status, SessionStatus.needsProfile);

    // Missing fields are explained, not silently ignored.
    await tester.tap(find.byKey(const Key('save-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('error-text')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name-field')), 'مريض تجريبي');
    await tester.tap(find.byKey(const Key('birth-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextButton).last); // the date picker's confirm button
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذكر'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('save-profile')));
    await tester.tap(find.byKey(const Key('save-profile')));
    await tester.pumpAndSettle();

    expect(session.status, SessionStatus.ready);
    final code = tester.widget<Text>(find.byKey(const Key('patient-code'))).data!;
    expect(code, matches(RegExp(r'^EG-[A-Z0-9]{4}-[A-Z0-9]{4}$')));
    expect(find.text('أهلاً، مريض'), findsOneWidget);

    await tester.tap(find.byKey(const Key('menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    expect(session.status, SessionStatus.signedOut);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    await _close(tester);
  });
}
