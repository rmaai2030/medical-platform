import 'package:flutter_test/flutter_test.dart';
import 'package:medical_app/clinic/models.dart';
import 'package:medical_app/clinic/store.dart';

/// A working day for the lab (not Friday), a few days ahead, at [hour].
DateTime _labDay(int hour) {
  var d = DateTime.now().add(const Duration(days: 2));
  if (d.weekday == DateTime.friday) d = d.add(const Duration(days: 1));
  return DateTime(d.year, d.month, d.day, hour);
}

void main() {
  late ClinicStore s;
  setUp(() => s = ClinicStore());

  group('walk-in patients at the lab', () {
    test('a registered patient is found by phone or by Patient ID', () {
      expect(s.findPatient('01000000001')!.id, 'pat-1');
      expect(s.findPatient(s.patient('pat-1').code)!.id, 'pat-1');
      expect(s.hasAccount('+201000000001'), isTrue);
    });

    test('a record opened by the lab has no account until the person logs in', () {
      expect(s.findPatient('01000000003')!.id, 'pat-3');
      expect(s.hasAccount('+201000000003'), isFalse);
    });

    test('an unknown person is registered, gets an SMS, and claims the record on first login', () {
      expect(s.findPatient('01000000077'), isNull);
      final p = s.registerWalkIn('lab-1', phone: '01000000077', fullName: 'كريمة حسن علي', birthDate: DateTime(1980), gender: 'female');
      expect(s.smsOutbox.last.phone, '+201000000077');
      expect(s.smsOutbox.last.text, contains(p.code));
      final o = s.walkInOrder('lab-1', p.id, ['صورة دم كاملة CBC']);
      s.advanceOrder(o.id);
      s.submitResult(o.id, 'الهيموجلوبين 12.1');

      final acc = Account(phone: '+201000000077', role: Role.patient, displayName: 'x');
      s.accounts.add(acc);
      s.claimRecordFor(acc);
      expect(acc.patientId, p.id);
      expect(s.ordersOfPatient(p.id).single.resultText, contains('12.1'));
    });

    test('registering an existing number, or a one-word name, is refused', () {
      expect(() => s.registerWalkIn('lab-1', phone: '01000000001', fullName: 'أحمد محمود', birthDate: DateTime(1980), gender: 'male'), throwsStateError);
      expect(() => s.registerWalkIn('lab-1', phone: '01000000078', fullName: 'أحمد', birthDate: DateTime(1980), gender: 'male'), throwsStateError);
    });
  });

  group('booking the lab or radiology center', () {
    test('a slot is full once it reaches the branch capacity', () {
      final at = _labDay(10);
      final cap = s.facility('lab-1').perSlot;
      for (var i = 0; i < cap; i++) {
        s.bookFacility(patientId: 'pat-1', facilityId: 'lab-1', at: at, tests: ['سكر صائم']);
      }
      expect(s.facilitySlots('lab-1', at).firstWhere((v) => v.at == at).free, isFalse);
      expect(() => s.bookFacility(patientId: 'pat-2', facilityId: 'lab-1', at: at, tests: ['سكر صائم']), throwsStateError);
    });

    test('home collection needs an address and a lab that offers it', () {
      final at = _labDay(11);
      expect(() => s.bookFacility(patientId: 'pat-1', facilityId: 'lab-1', at: at, tests: ['سكر صائم'], home: true), throwsStateError);
      expect(() => s.bookFacility(patientId: 'pat-1', facilityId: 'rad-1', at: at, tests: ['أشعة عادية على الصدر'], home: true), throwsStateError);
      final o = s.bookFacility(patientId: 'pat-1', facilityId: 'lab-1', at: at, tests: ['سكر صائم'], home: true, address: 'شارع النيل 5');
      expect(o.homeCollection, isTrue);
      expect(o.status, OrderStatus.scheduled);
    });

    test("a doctor's order without a time gets one", () {
      final o = s.orders.firstWhere((x) => x.patientId == 'pat-2' && x.facilityId == 'lab-1');
      final at = _labDay(12);
      s.bookFacility(patientId: 'pat-2', facilityId: 'lab-1', at: at, orderId: o.id);
      expect(o.scheduledAt, at);
      expect(() => s.bookFacility(patientId: 'pat-1', facilityId: 'lab-1', at: at, orderId: o.id), throwsStateError);
    });
  });

  group('smart search', () {
    test('understands specialty, soonest and city', () {
      final i = s.understand('عايز دكتور باطنة أقرب موعد في المنصورة');
      expect(i.specialty, 'باطنة');
      expect(i.sort, 'soonest');
      expect(i.city, 'المنصورة');
      expect(s.searchByIntent(i).map((d) => d.id), contains('doc-1'));
    });

    test('a symptom suggests a specialty and says it is not a diagnosis', () {
      final i = s.understand('ابني عنده سخونية');
      expect(i.specialty, 'أطفال وحديثي الولادة');
      expect(i.fromSymptom, isTrue);
    });

    test('home visit, cheapest and female doctor filters', () {
      expect(s.understand('كشف منزلي').type, VisitType.home);
      expect(s.searchByIntent(s.understand('كشف منزلي')).every((d) => d.homeFee != null), isTrue);
      expect(s.understand('دكتورة جلدية أرخص').sort, 'fee');
      expect(s.searchByIntent(s.understand('دكتورة جلدية')).single.id, 'doc-4');
    });
  });

  group('reviews', () {
    test('only after a visit that happened, once', () {
      final done = s.appointments.firstWhere((a) => a.patientId == 'pat-2' && a.status == ApptStatus.done);
      final before = s.ratingOf('doc-1').count;
      expect(() => s.addReview(done.id, 'pat-1', 5, ''), throwsStateError);
      s.addReview(done.id, 'pat-2', 4, 'كويس');
      expect(s.ratingOf('doc-1').count, before + 1);
      expect(() => s.addReview(done.id, 'pat-2', 5, ''), throwsStateError);
      final booked = s.appointments.firstWhere((a) => a.status == ApptStatus.booked);
      expect(() => s.addReview(booked.id, booked.patientId, 5, ''), throwsStateError);
    });
  });

  group('queue', () {
    test('the second patient of the day has one ahead', () {
      final today = s.appointmentsOfDoctorOn('doc-1', DateTime.now());
      expect(s.queueOf(today[0].id)!.ahead, 0);
      expect(s.queueOf(today[1].id)!.ahead, 1);
      s.finishVisit(doctorId: 'doc-1', patientId: today[0].patientId, appointmentId: today[0].id, complaint: 'x', diagnosis: 'y');
      expect(s.queueOf(today[1].id)!.ahead, 0);
    });
  });

  group('prescriptions', () {
    test('refill: the doctor approves and a new prescription is issued', () {
      final rx = s.prescriptionsOfPatient('pat-1').first;
      final r = s.requestRefill(rx.id, 'pat-1');
      expect(() => s.requestRefill(rx.id, 'pat-1'), throwsStateError);
      expect(() => s.decideRefill(r.id, 'doc-2', true), throwsStateError);
      s.decideRefill(r.id, 'doc-1', true);
      final fresh = s.prescriptionById(r.newRxId)!;
      expect(fresh.status, RxStatus.fresh);
      expect(fresh.items.first.dispensedQty, 0);
      expect(s.notificationsOf('pat-1').first.title, contains('تجديد'));
    });

    test('sent to a pharmacy once; pharmacies with the medicines come first', () {
      final rx = s.prescriptionsOfPatient('pat-2').firstWhere((r) => !r.closed);
      expect(s.pharmaciesFor(rx.id).first.available, greaterThan(0));
      expect(() => s.sendToPharmacy(rx.id, 'ph-1', delivery: true), throwsStateError);
      final o = s.sendToPharmacy(rx.id, 'ph-1', delivery: true, address: 'شارع الجيش 3');
      expect(() => s.sendToPharmacy(rx.id, 'ph-2'), throwsStateError);
      s.setPharmacyOrder(o.id, PharmacyOrderStatus.preparing);
      expect(s.notificationsOf('pat-2').first.title, contains('جاري التحضير'));
    });
  });

  group('consent and privacy', () {
    test('a doctor with no relation may open a record only after consent, until revoked', () {
      expect(s.doctorMayOpen('doc-3', 'pat-1'), isFalse);
      s.grantConsent('pat-1', 'doc-3');
      expect(s.doctorMayOpen('doc-3', 'pat-1'), isTrue);
      s.revokeConsent('pat-1', 'doc-3');
      expect(s.doctorMayOpen('doc-3', 'pat-1'), isFalse);
    });
  });

  group('family, vitals, reminders, ads', () {
    test('a family member gets a separate record the account can switch to', () {
      final kid = s.addFamilyMember('+201000000001', fullName: 'ياسين أحمد محمود', birthDate: DateTime(2019, 3, 1), gender: 'male');
      expect(kid.code, isNot(s.patient('pat-1').code));
      s.switchProfile('+201000000001', kid.id);
      expect(s.accountByPhone('+201000000001')!.activePatientId, kid.id);
      expect(() => s.switchProfile('+201000000001', 'pat-2'), throwsStateError);
    });

    test('impossible readings are refused', () {
      expect(() => s.addVital('pat-1', VitalKind.bloodPressure, 80, value2: 120), throwsStateError);
      expect(() => s.addVital('pat-1', VitalKind.sugar, 5000), throwsStateError);
      s.addVital('pat-1', VitalKind.weight, 82.5);
      expect(s.vitalsOf('pat-1', VitalKind.weight).single.value, 82.5);
    });

    test('a dose is ticked and unticked', () {
      final r = s.remindersOf('pat-1').first;
      final today = DateTime.now();
      s.toggleTaken(r.id, today, r.times.first);
      expect(r.taken, hasLength(1));
      s.toggleTaken(r.id, today, r.times.first);
      expect(r.taken, isEmpty);
    });

    test('ads show only after approval; therapeutic claims are refused', () {
      expect(s.adsFor('الدقهلية').every((a) => a.status == AdStatus.approved), isTrue);
      expect(() => s.submitAd(ownerName: 'x', title: 'علاج نهائي للسكر', body: 'تعال'), throwsStateError);
      final a = s.submitAd(ownerName: 'معمل', title: 'باقة الغدة', body: 'تحاليل الغدة الدرقية', governorate: 'الدقهلية');
      expect(s.adsFor('الدقهلية'), isNot(contains(a)));
      s.reviewAd(a.id, true);
      expect(s.adsFor('الدقهلية'), contains(a));
      expect(s.adsFor('أسوان'), isNot(contains(a)));
    });
  });
}
