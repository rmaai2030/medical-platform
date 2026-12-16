import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medical_app/app.dart';
import 'package:medical_app/clinic/models.dart';
import 'package:medical_app/clinic/store.dart';
import 'package:medical_app/data/demo_api.dart';
import 'package:medical_app/state/session.dart';

Future<ClinicStore> _startApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final store = ClinicStore();
  final session = Session(DemoApi(store: store, delay: Duration.zero));
  await session.start();
  await tester.pumpWidget(MedicalApp(session: session, store: store));
  await tester.pumpAndSettle();
  return store;
}

/// Taps a widget, scrolling the front screen's list down to it first if it is not built yet.
/// Scrolls the screen's list until [f] is built and visible.
Future<void> _show(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    final list = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(f, 200, scrollable: list);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    final list = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(f, 200, scrollable: list);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _loginAs(WidgetTester tester, String phone) => _tap(tester, find.byKey(Key('demo-$phone')));

Future<void> _logout(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('تسجيل الخروج'));
  await tester.pumpAndSettle();
}

/// The phone's back action: closes the front screen.
Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('every demo account opens its own home screen', (tester) async {
    await _startApp(tester);
    final expected = {
      '+201000000001': 'رقمك الطبي',
      '+201000000010': 'عيادتي',
      '+201000000020': 'صرف روشتة',
      '+201000000030': 'المعمل',
      '+201000000040': 'مركز الأشعة',
    };
    for (final e in expected.entries) {
      await _loginAs(tester, e.key);
      expect(find.text(e.value), findsWidgets, reason: 'home of ${e.key}');
      await _logout(tester);
    }
    await _close(tester);
  });

  testWidgets('full cycle: doctor prescribes, allergy warning, pharmacy dispenses, patient sees it', (tester) async {
    final store = await _startApp(tester);

    // Doctor opens today's first patient (Ahmed, allergic to penicillin).
    await _loginAs(tester, '+201000000010');
    await _tap(tester, find.text('أحمد محمود عبد الله').first);
    expect(find.textContaining('حساسية: بنسلين'), findsOneWidget);
    await _show(tester, find.byKey(const Key('diagnosis')));
    await tester.enterText(find.byKey(const Key('diagnosis')), 'التهاب حلق');

    // Augmentin is a penicillin: the doctor is warned and drops it.
    await _tap(tester, find.byKey(const Key('add-drug')));
    await tester.enterText(find.byKey(const Key('drug-search')), 'aug');
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('drug-d4')));
    await _tap(tester, find.byKey(const Key('add-drug-confirm')));
    expect(find.text('تنبيه حساسية'), findsOneWidget);
    await _tap(tester, find.text('إلغاء الدواء'));

    // Search by active ingredient instead.
    await _tap(tester, find.byKey(const Key('add-drug')));
    await tester.enterText(find.byKey(const Key('drug-search')), 'paracet');
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('drug-d1')));
    await _tap(tester, find.byKey(const Key('add-drug-confirm')));
    expect(find.text('تنبيه حساسية'), findsNothing);
    await _tap(tester, find.byKey(const Key('finish-visit')));

    final rx = store.prescriptions.lastWhere((r) => r.patientId == 'pat-1');
    expect(rx.items.single.name, 'Panadol 500mg');
    expect(rx.status, RxStatus.fresh);
    await _logout(tester);

    // The pharmacy types the code and dispenses.
    await _loginAs(tester, '+201000000020');
    await tester.enterText(find.byKey(const Key('rx-code-field')), rx.code);
    await _tap(tester, find.byKey(const Key('open-rx')));
    await _tap(tester, find.byKey(const Key('qty-plus-0')));
    await _tap(tester, find.byKey(const Key('confirm-dispense')));
    expect(rx.status, RxStatus.dispensed);
    await _back(tester);
    await _logout(tester);

    // The patient sees it as dispensed.
    await _loginAs(tester, '+201000000001');
    await _tap(tester, find.byKey(const Key('tile-rx')));
    expect(find.text(RxStatus.dispensed.label), findsWidgets);
    await _close(tester);
  });

  testWidgets('lab moves an order to its result and the patient reads it', (tester) async {
    final store = await _startApp(tester);
    final order = store.ordersOfFacility('lab-1').firstWhere((o) => o.status == OrderStatus.fresh);

    await _loginAs(tester, '+201000000030');
    await _tap(tester, find.byKey(Key('center-order-${order.id}')));
    for (var i = 0; i < 4; i++) {
      await _tap(tester, find.byKey(const Key('advance-order')));
    }
    expect(order.status, OrderStatus.inProgress);
    await tester.enterText(find.byKey(const Key('result-field')), 'الهيموجلوبين 12.1 جم/دل');
    await _tap(tester, find.byKey(const Key('submit-result')));
    expect(order.status, OrderStatus.resultReady);
    await _back(tester);
    await _logout(tester);

    await _loginAs(tester, '+201000000002');
    await _tap(tester, find.byKey(const Key('tile-results')));
    await _tap(tester, find.byKey(Key('order-${order.id}')));
    expect(find.text('الهيموجلوبين 12.1 جم/دل'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a patient walks into the lab: found by phone, order opened at the desk', (tester) async {
    final store = await _startApp(tester);
    await _loginAs(tester, '+201000000030');
    await _tap(tester, find.byKey(const Key('walk-in')));
    await tester.enterText(find.byKey(const Key('walkin-query')), '01000000003');
    await _tap(tester, find.byKey(const Key('walkin-search')));
    expect(find.byKey(const Key('walkin-found')), findsOneWidget);
    expect(find.textContaining('لسه ما دخلش التطبيق'), findsOneWidget);
    await _tap(tester, find.text('سكر صائم'));
    await _tap(tester, find.text('افتح الطلب وابدأ'));
    final o = store.ordersOfPatient('pat-3').single;
    expect(o.notes, contains('حضر'));
    expect(find.text(o.code), findsOneWidget);
    await _close(tester);
  });

  testWidgets('smart search understands the sentence and offers the nearest slot', (tester) async {
    await _startApp(tester);
    await _loginAs(tester, '+201000000002');
    await _tap(tester, find.byKey(const Key('tile-book')));
    await tester.enterText(find.byKey(const Key('smart-search')), 'دكتور باطنة أقرب موعد');
    await _tap(tester, find.byKey(const Key('smart-go')));
    expect(find.byKey(const Key('understood')), findsOneWidget);
    expect(find.text('التخصص: باطنة'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('the booking screen lists labs and radiology centers', (tester) async {
    await _startApp(tester);
    await _loginAs(tester, '+201000000002');
    await _tap(tester, find.byKey(const Key('tile-book')));
    await _tap(tester, find.text('تحاليل'));
    expect(find.byKey(const Key('center-lab-1')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('center-lab-1')));
    expect(find.text('احجز تحليل أو أشعة'), findsOneWidget);
    await _close(tester);
  });
}
