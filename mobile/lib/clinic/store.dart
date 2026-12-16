import 'dart:math';

import 'package:flutter/foundation.dart';

import 'catalog.dart';
import 'models.dart';

/// All clinical data the screens use, with the rules that guard it.
/// In the demo it lives in memory with invented people; in phase 1 the same
/// methods are backed by the server.
class ClinicStore extends ChangeNotifier {
  ClinicStore({Random? random}) : _random = random ?? Random() {
    reset(notify: false);
  }

  final Random _random;
  static const _alphabet = '23456789ABCDEFGHJKMNPQRSTVWXYZ';

  final accounts = <Account>[];
  final patients = <String, PatientRec>{};
  final doctors = <String, Doctor>{};
  final facilities = <String, Facility>{};
  final appointments = <Appointment>[];
  final encounters = <Encounter>[];
  final prescriptions = <Prescription>[];
  final orders = <ServiceOrder>[];
  int _seq = 0;

  String _id(String prefix) => '$prefix-${++_seq}';

  String _code(String prefix) {
    final body = List.generate(7, (_) => _alphabet[_random.nextInt(_alphabet.length)]).join();
    var sum = 0;
    for (var i = 0; i < body.length; i++) {
      sum += _alphabet.indexOf(body[i]) * (i + 2);
    }
    final full = body + _alphabet[sum % _alphabet.length];
    return '$prefix-${full.substring(0, 4)}-${full.substring(4)}';
  }

  // ---------------------------------------------------------------- lookups

  Account? accountByPhone(String phone) {
    for (final a in accounts) {
      if (a.phone == phone) return a;
    }
    return null;
  }

  PatientRec patient(String id) => patients[id]!;
  Doctor doctor(String id) => doctors[id]!;
  Facility facility(String id) => facilities[id]!;

  List<Facility> facilitiesOf(FacilityType t) => facilities.values.where((f) => f.type == t).toList();

  List<String> get specialties => doctors.values.map((d) => d.specialty).toSet().toList()..sort();

  List<Doctor> findDoctors({String? specialty}) =>
      doctors.values.where((d) => specialty == null || d.specialty == specialty).toList();

  // ---------------------------------------------------------- appointments

  /// Free slots for one day, in the doctor's working hours, not in the past.
  List<DateTime> freeSlots(String doctorId, DateTime day) {
    final d = doctor(doctorId);
    if (!d.workDays.contains(day.weekday)) return const [];
    final taken = appointments
        .where((a) => a.doctorId == doctorId && a.status != ApptStatus.cancelled)
        .map((a) => a.start)
        .toSet();
    final now = DateTime.now();
    final out = <DateTime>[];
    var t = DateTime(day.year, day.month, day.day, d.startHour);
    final end = DateTime(day.year, day.month, day.day, d.endHour);
    while (t.isBefore(end)) {
      if (t.isAfter(now) && !taken.contains(t)) out.add(t);
      t = t.add(Duration(minutes: d.slotMinutes));
    }
    return out;
  }

  /// Every coming slot of a day as the patient sees it: free, or already booked.
  List<({DateTime at, bool free})> slotsView(String doctorId, DateTime day) {
    final d = doctor(doctorId);
    if (!d.workDays.contains(day.weekday)) return const [];
    final free = freeSlots(doctorId, day).toSet();
    final now = DateTime.now();
    final out = <({DateTime at, bool free})>[];
    var t = DateTime(day.year, day.month, day.day, d.startHour);
    final end = DateTime(day.year, day.month, day.day, d.endHour);
    while (t.isBefore(end)) {
      if (t.isAfter(now)) out.add((at: t, free: free.contains(t)));
      t = t.add(Duration(minutes: d.slotMinutes));
    }
    return out;
  }

  /// The nearest free slot at or after [from], within 30 days.
  DateTime? nextFree(String doctorId, DateTime from) {
    for (var i = 0; i < 30; i++) {
      final day = DateTime(from.year, from.month, from.day + i);
      for (final s in freeSlots(doctorId, day)) {
        if (!s.isBefore(from)) return s;
      }
    }
    return null;
  }

  /// Books a slot. If another patient took it a moment earlier, it is refused,
  /// and the screen offers the nearest free slot instead.
  Appointment book(String patientId, String doctorId, DateTime start) {
    final clash = appointments.any((a) => a.doctorId == doctorId && a.start == start && a.status != ApptStatus.cancelled);
    if (clash) throw StateError('الموعد ده اتحجز حالاً. اختر موعداً آخر');
    final a = Appointment(id: _id('apt'), patientId: patientId, doctorId: doctorId, start: start);
    appointments.add(a);
    notifyListeners();
    return a;
  }

  void cancelAppointment(String id) {
    appointments.firstWhere((a) => a.id == id).status = ApptStatus.cancelled;
    notifyListeners();
  }

  List<Appointment> appointmentsOfPatient(String patientId) =>
      appointments.where((a) => a.patientId == patientId).toList()..sort((a, b) => a.start.compareTo(b.start));

  List<Appointment> appointmentsOfDoctorOn(String doctorId, DateTime day) => appointments
      .where((a) => a.doctorId == doctorId && _sameDay(a.start, day) && a.status != ApptStatus.cancelled)
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));

  /// A doctor may open a patient's file only through a relation: an appointment
  /// with them, or a visit or prescription they wrote. Never from the role alone.
  bool doctorMayOpen(String doctorId, String patientId) =>
      appointments.any((a) => a.doctorId == doctorId && a.patientId == patientId && a.status != ApptStatus.cancelled) ||
      encounters.any((e) => e.doctorId == doctorId && e.patientId == patientId);

  // ---------------------------------------------------------------- drugs

  List<Drug> searchDrugs(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return demoDrugs
        .where((d) => d.trade.toLowerCase().contains(q) || d.ingredient.toLowerCase().contains(q))
        .take(8)
        .toList();
  }

  Drug? drug(String? id) {
    for (final d in demoDrugs) {
      if (d.id == id) return d;
    }
    return null;
  }

  /// Same active ingredient, strength and form.
  List<Drug> alternativesFor(RxItem item) {
    if (item.manual || item.drugId == null) return const [];
    return demoDrugs
        .where((d) => d.id != item.drugId && d.ingredient == item.ingredient && d.strength == item.strength && d.form == item.form)
        .toList();
  }

  // ---------------------------------------------------------------- visits

  /// Ends a visit: records it, issues the prescription and sends the orders.
  Encounter finishVisit({
    required String doctorId,
    required String patientId,
    String? appointmentId,
    required String complaint,
    required String diagnosis,
    String notes = '',
    List<RxItem> rxItems = const [],
    String rxNotes = '',
    List<String> labTests = const [],
    String? labId,
    List<String> radiologyTests = const [],
    String? radiologyId,
  }) {
    if (!doctorMayOpen(doctorId, patientId)) throw StateError('لا يوجد موعد أو موافقة تسمح بفتح ملف هذا المريض');
    if (rxItems.any((i) => drug(i.drugId)?.controlled ?? false)) {
      throw StateError('الأدوية المخدرة والمؤثرات العقلية لا تُكتب إلكترونياً في هذه المرحلة');
    }
    final now = DateTime.now();
    String? rxId;
    if (rxItems.isNotEmpty) {
      final rx = Prescription(
        id: _id('rx'),
        code: _code('RX'),
        patientId: patientId,
        doctorId: doctorId,
        issuedAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        items: rxItems,
        notes: rxNotes,
      );
      prescriptions.add(rx);
      rxId = rx.id;
    }
    final orderIds = <String>[];
    if (labTests.isNotEmpty && labId != null) {
      orderIds.add(_newOrder(OrderType.lab, patientId, labId, labTests, doctorId: doctorId).id);
    }
    if (radiologyTests.isNotEmpty && radiologyId != null) {
      orderIds.add(_newOrder(OrderType.radiology, patientId, radiologyId, radiologyTests, doctorId: doctorId).id);
    }
    final e = Encounter(
      id: _id('enc'),
      patientId: patientId,
      doctorId: doctorId,
      at: now,
      complaint: complaint,
      diagnosis: diagnosis,
      notes: notes,
      rxId: rxId,
      orderIds: orderIds,
    );
    encounters.add(e);
    if (appointmentId != null) {
      appointments.firstWhere((a) => a.id == appointmentId).status = ApptStatus.done;
    }
    notifyListeners();
    return e;
  }

  // --------------------------------------------------------- prescriptions

  void _expireOld() {
    final now = DateTime.now();
    for (final rx in prescriptions) {
      if (!rx.closed && rx.expiresAt.isBefore(now)) rx.status = RxStatus.expired;
    }
  }

  List<Prescription> prescriptionsOfPatient(String patientId) {
    _expireOld();
    return prescriptions.where((r) => r.patientId == patientId).toList()..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
  }

  List<Prescription> prescriptionsByDoctor(String doctorId) =>
      prescriptions.where((r) => r.doctorId == doctorId).toList()..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

  List<Prescription> prescriptionsSeenBy(String pharmacyId) => prescriptions
      .where((r) => r.events.any((e) => e.pharmacyId == pharmacyId))
      .toList()
    ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

  Prescription? prescriptionById(String? id) {
    for (final r in prescriptions) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// The pharmacy looks a prescription up by its code (typed or from the QR).
  Prescription? openByCode(String rawCode, String pharmacyId) {
    _expireOld();
    final code = rawCode.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    for (final rx in prescriptions) {
      if (rx.code.replaceAll('-', '') == code || rx.code.replaceAll('-', '') == 'RX$code') {
        if (rx.status == RxStatus.fresh) {
          rx.status = RxStatus.opened;
          rx.events.add(DispenseEvent(at: DateTime.now(), pharmacyId: pharmacyId, summary: 'فتحت الصيدلية الروشتة'));
          notifyListeners();
        }
        return rx;
      }
    }
    return null;
  }

  /// Records what was actually given, line by line. Nothing can be given twice:
  /// quantities beyond what remains are refused, and a closed prescription is refused.
  void dispense(String rxId, String pharmacyId, Map<int, DispenseAction> actions) {
    _expireOld();
    final rx = prescriptions.firstWhere((r) => r.id == rxId);
    if (rx.closed) throw StateError('الروشتة ${rx.status.label}، لا يمكن الصرف منها');
    for (final entry in actions.entries) {
      final item = rx.items[entry.key];
      final a = entry.value;
      if (a.qty < 0 || a.qty > item.remaining) throw StateError('الكمية أكبر من المتبقي في الروشتة لـ ${item.name}');
      if (a.substituteName != null && !item.substitutionAllowed) {
        throw StateError('الطبيب لم يسمح ببديل لـ ${item.name}');
      }
    }
    final parts = <String>[];
    for (final entry in actions.entries) {
      final item = rx.items[entry.key];
      final a = entry.value;
      if (a.unavailable && a.qty == 0) {
        item.unavailable = true;
        parts.add('${item.name}: غير متوفر');
        continue;
      }
      if (a.qty == 0) continue;
      item.dispensedQty += a.qty;
      item.unavailable = false;
      if (a.substituteName != null) item.dispensedAs = a.substituteName;
      parts.add('${a.substituteName ?? item.name} × ${a.qty}');
    }
    if (parts.isEmpty) throw StateError('لم تحدد أي دواء للصرف');
    final allDone = rx.items.every((i) => i.remaining == 0);
    final anyDone = rx.items.any((i) => i.dispensedQty > 0);
    rx.status = allDone ? RxStatus.dispensed : (anyDone ? RxStatus.partial : RxStatus.opened);
    rx.events.add(DispenseEvent(at: DateTime.now(), pharmacyId: pharmacyId, summary: parts.join('، ')));
    notifyListeners();
  }

  void cancelPrescription(String rxId, String doctorId) {
    final rx = prescriptions.firstWhere((r) => r.id == rxId && r.doctorId == doctorId);
    if (rx.items.any((i) => i.dispensedQty > 0)) throw StateError('صُرف جزء من الروشتة، لا يمكن إلغاؤها');
    rx.status = RxStatus.cancelled;
    notifyListeners();
  }

  // --------------------------------------------------------------- orders

  ServiceOrder _newOrder(OrderType type, String patientId, String facilityId, List<String> tests, {String? doctorId, String notes = ''}) {
    final o = ServiceOrder(
      id: _id('ord'),
      code: _code(type == OrderType.lab ? 'LB' : 'RD'),
      type: type,
      patientId: patientId,
      facilityId: facilityId,
      tests: tests,
      createdAt: DateTime.now(),
      doctorId: doctorId,
      notes: notes,
    );
    orders.add(o);
    return o;
  }

  /// The patient books a lab test or a scan directly, without a doctor.
  ServiceOrder orderByPatient(OrderType type, String patientId, String facilityId, List<String> tests) {
    final o = _newOrder(type, patientId, facilityId, tests);
    notifyListeners();
    return o;
  }

  List<ServiceOrder> ordersOfFacility(String facilityId) =>
      orders.where((o) => o.facilityId == facilityId).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<ServiceOrder> ordersOfPatient(String patientId) =>
      orders.where((o) => o.patientId == patientId).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<ServiceOrder> ordersByDoctor(String doctorId) =>
      orders.where((o) => o.doctorId == doctorId).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Moves an order one step forward in its flow.
  void advanceOrder(String orderId, {DateTime? scheduledAt}) {
    final o = orders.firstWhere((x) => x.id == orderId);
    final flow = orderFlow(o.type);
    final i = flow.indexOf(o.status);
    if (i < 0 || i >= flow.length - 2) throw StateError('أدخل النتيجة لإكمال الطلب');
    final next = flow[i + 1];
    if (next == OrderStatus.scheduled) o.scheduledAt = scheduledAt ?? DateTime.now().add(const Duration(hours: 2));
    o.status = next;
    notifyListeners();
  }

  void cancelOrder(String orderId) {
    final o = orders.firstWhere((x) => x.id == orderId);
    if (o.status == OrderStatus.resultReady || o.status == OrderStatus.completed) throw StateError('الطلب مكتمل');
    o.status = OrderStatus.cancelled;
    notifyListeners();
  }

  /// Saves the result; the patient and the requesting doctor see it at once.
  void submitResult(String orderId, String text) {
    final o = orders.firstWhere((x) => x.id == orderId);
    if (text.trim().isEmpty) throw StateError('اكتب النتيجة أولاً');
    if (o.status == OrderStatus.cancelled) throw StateError('الطلب ملغي');
    o.resultText = text.trim();
    o.resultAt = DateTime.now();
    o.status = OrderStatus.resultReady;
    notifyListeners();
  }

  // ------------------------------------------------------------- timeline

  List<TimelineEntry> timeline(String patientId) {
    final out = <TimelineEntry>[];
    for (final e in encounters.where((e) => e.patientId == patientId)) {
      out.add(TimelineEntry(at: e.at, kind: TimelineKind.visit, title: 'زيارة: ${doctor(e.doctorId).name}', subtitle: e.diagnosis, refId: e.id));
    }
    for (final r in prescriptions.where((r) => r.patientId == patientId)) {
      out.add(TimelineEntry(
        at: r.issuedAt,
        kind: TimelineKind.prescription,
        title: 'روشتة ${r.code}',
        subtitle: '${r.items.map((i) => i.name).join('، ')} · ${r.status.label}',
        refId: r.id,
      ));
    }
    for (final o in orders.where((o) => o.patientId == patientId && o.status != OrderStatus.cancelled)) {
      out.add(TimelineEntry(
        at: o.resultAt ?? o.createdAt,
        kind: o.type == OrderType.lab ? TimelineKind.lab : TimelineKind.radiology,
        title: o.tests.join('، '),
        subtitle: '${facility(o.facilityId).name} · ${o.status.label}',
        refId: o.id,
      ));
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  // ------------------------------------------------------------- patients

  PatientRec createPatient({required String phone, required String fullName, required DateTime birthDate, required String gender, String? governorate}) {
    final p = PatientRec(
      id: _id('pat'),
      code: _code('EG'),
      fullName: fullName,
      birthDate: birthDate,
      gender: gender,
      phone: phone,
      governorate: governorate,
    );
    patients[p.id] = p;
    notifyListeners();
    return p;
  }

  // ----------------------------------------------------------------- seed

  void reset({bool notify = true}) {
    accounts.clear();
    patients.clear();
    doctors.clear();
    facilities.clear();
    appointments.clear();
    encounters.clear();
    prescriptions.clear();
    orders.clear();
    _seq = 0;
    seedDemo(this);
    if (notify) notifyListeners();
  }

  // Used only by the seed to build history with past dates.
  Prescription seedPrescription(String patientId, String doctorId, DateTime at, List<RxItem> items, {RxStatus status = RxStatus.fresh}) {
    final rx = Prescription(
      id: _id('rx'),
      code: _code('RX'),
      patientId: patientId,
      doctorId: doctorId,
      issuedAt: at,
      expiresAt: at.add(const Duration(days: 7)),
      items: items,
      status: status,
    );
    prescriptions.add(rx);
    return rx;
  }

  ServiceOrder seedOrder(OrderType type, String patientId, String facilityId, List<String> tests, DateTime at, {String? doctorId}) {
    final o = ServiceOrder(
      id: _id('ord'),
      code: _code(type == OrderType.lab ? 'LB' : 'RD'),
      type: type,
      patientId: patientId,
      facilityId: facilityId,
      tests: tests,
      createdAt: at,
      doctorId: doctorId,
    );
    orders.add(o);
    return o;
  }

  Encounter seedEncounter(Encounter e) {
    encounters.add(e);
    return e;
  }

  String nextId(String prefix) => _id(prefix);
  String newPatientCode() => _code('EG');
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
