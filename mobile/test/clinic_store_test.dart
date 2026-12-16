import 'package:flutter_test/flutter_test.dart';
import 'package:medical_app/clinic/models.dart';
import 'package:medical_app/clinic/store.dart';

RxItem _item({String drugId = 'd1', String name = 'Panadol 500mg', bool sub = true, int qty = 2}) => RxItem(
      drugId: drugId,
      name: name,
      ingredient: 'Paracetamol',
      strength: '500mg',
      form: 'أقراص',
      dose: 'قرص',
      frequency: 'كل 8 ساعات',
      duration: '3 أيام',
      substitutionAllowed: sub,
      quantity: qty,
    );

void main() {
  late ClinicStore s;
  setUp(() => s = ClinicStore());

  test('seed has every role and today\'s appointments for the demo doctor', () {
    expect(Role.values.every((r) => s.accounts.any((a) => a.role == r)), isTrue);
    expect(s.appointmentsOfDoctorOn('doc-1', DateTime.now()), hasLength(2));
  });

  test('a booked slot cannot be booked twice and disappears from free slots', () {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    var day = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    if (day.weekday == DateTime.friday) day = DateTime(day.year, day.month, day.day + 1);
    final slots = s.freeSlots('doc-1', day);
    expect(slots, isNotEmpty);
    s.book('pat-2', 'doc-1', slots.first);
    expect(s.freeSlots('doc-1', day), isNot(contains(slots.first)));
    expect(() => s.book('pat-1', 'doc-1', slots.first), throwsStateError);
  });

  test('booked slots show as taken and the nearest free slot is suggested', () {
    var day = DateTime.now().add(const Duration(days: 1));
    day = DateTime(day.year, day.month, day.day);
    if (day.weekday == DateTime.friday) day = DateTime(day.year, day.month, day.day + 1);
    final slots = s.freeSlots('doc-1', day);
    s.book('pat-2', 'doc-1', slots.first);
    final view = s.slotsView('doc-1', day);
    expect(view.firstWhere((v) => v.at == slots.first).free, isFalse);
    expect(view.where((v) => v.free).length, slots.length - 1);
    expect(s.nextFree('doc-1', slots.first), slots[1]);
    expect(() => s.book('pat-1', 'doc-1', slots.first), throwsStateError);
  });

  test('a doctor opens a file only through an appointment or a past visit', () {
    expect(s.doctorMayOpen('doc-1', 'pat-1'), isTrue);
    expect(s.doctorMayOpen('doc-3', 'pat-1'), isFalse);
    expect(
      () => s.finishVisit(doctorId: 'doc-3', patientId: 'pat-1', complaint: '', diagnosis: 'x'),
      throwsStateError,
    );
  });

  test('a visit issues the prescription and the orders together', () {
    final e = s.finishVisit(
      doctorId: 'doc-1',
      patientId: 'pat-1',
      complaint: 'كحة',
      diagnosis: 'نزلة برد',
      rxItems: [_item()],
      labTests: ['صورة دم كاملة CBC'],
      labId: 'lab-1',
    );
    final rx = s.prescriptionById(e.rxId)!;
    expect(rx.code, matches(RegExp(r'^RX-[A-Z0-9]{4}-[A-Z0-9]{4}$')));
    expect(rx.status, RxStatus.fresh);
    expect(s.ordersOfFacility('lab-1').first.patientId, 'pat-1');
    expect(s.timeline('pat-1').first.at.isAfter(DateTime.now().subtract(const Duration(minutes: 1))), isTrue);
  });

  test('controlled drugs cannot be prescribed electronically', () {
    final xanax = RxItem(drugId: 'd20', name: 'Xanax 0.5mg', dose: 'قرص', frequency: 'قبل النوم', duration: '7 أيام');
    expect(() => s.finishVisit(doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', rxItems: [xanax]), throwsStateError);
  });

  test('partial then full dispensing, and nothing can be dispensed twice', () {
    final e = s.finishVisit(doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', rxItems: [_item(qty: 2)]);
    final rx = s.openByCode(s.prescriptionById(e.rxId)!.code.toLowerCase(), 'ph-1')!;
    expect(rx.status, RxStatus.opened);

    s.dispense(rx.id, 'ph-1', {0: const DispenseAction(qty: 1)});
    expect(rx.status, RxStatus.partial);

    // Another pharmacy can give the rest, but not more than the rest.
    expect(() => s.dispense(rx.id, 'ph-2', {0: const DispenseAction(qty: 2)}), throwsStateError);
    s.dispense(rx.id, 'ph-2', {0: const DispenseAction(qty: 1)});
    expect(rx.status, RxStatus.dispensed);
    expect(() => s.dispense(rx.id, 'ph-1', {0: const DispenseAction(qty: 1)}), throwsStateError);
  });

  test('a substitute is refused when the doctor did not allow it, and offered when allowed', () {
    final e = s.finishVisit(doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', rxItems: [_item(sub: false), _item()]);
    final rx = s.prescriptionById(e.rxId)!;
    expect(() => s.dispense(rx.id, 'ph-1', {0: const DispenseAction(qty: 1, substituteName: 'Abimol 500mg')}), throwsStateError);
    final alts = s.alternativesFor(rx.items[1]).map((d) => d.trade);
    expect(alts, containsAll(['Abimol', 'Paramol']));
    expect(alts, isNot(contains('Panadol')));
    s.dispense(rx.id, 'ph-1', {1: const DispenseAction(qty: 2, substituteName: 'Abimol 500mg')});
    expect(rx.items[1].dispensedAs, 'Abimol 500mg');
    expect(rx.status, RxStatus.partial);
  });

  test('an unknown code finds nothing; an expired prescription cannot be dispensed', () {
    expect(s.openByCode('RX-0000-0000', 'ph-1'), isNull);
    final old = s.seedPrescription('pat-1', 'doc-1', DateTime.now().subtract(const Duration(days: 30)), [_item()]);
    s.openByCode(old.code, 'ph-1');
    expect(old.status, RxStatus.expired);
    expect(() => s.dispense(old.id, 'ph-1', {0: const DispenseAction(qty: 1)}), throwsStateError);
  });

  test('a lab order moves through its steps and its result reaches the patient', () {
    final o = s.ordersOfFacility('lab-1').firstWhere((x) => x.status == OrderStatus.fresh);
    expect(() => s.submitResult(o.id, ''), throwsStateError);
    s.advanceOrder(o.id); // accepted
    s.advanceOrder(o.id); // scheduled
    expect(o.scheduledAt, isNotNull);
    s.advanceOrder(o.id); // sample taken
    s.advanceOrder(o.id); // in progress
    expect(() => s.advanceOrder(o.id), throwsStateError); // the last step is the result
    s.submitResult(o.id, 'الهيموجلوبين 12.1');
    expect(o.status, OrderStatus.resultReady);
    expect(s.ordersOfPatient(o.patientId).firstWhere((x) => x.id == o.id).resultText, 'الهيموجلوبين 12.1');
  });

  test('reset brings back the starting data', () {
    s.finishVisit(doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', rxItems: [_item()]);
    final before = s.prescriptions.length;
    s.reset();
    expect(s.prescriptions.length, lessThan(before));
  });
}
