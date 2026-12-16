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
  final reviews = <Review>[];
  final refills = <RefillRequest>[];
  final pharmacyOrders = <PharmacyOrder>[];
  final consents = <Consent>[];
  final accessLog = <AccessEntry>[];
  final notifications = <AppNotification>[];
  final externalRecords = <ExternalRecord>[];
  final vitals = <Vital>[];
  final reminders = <MedReminder>[];
  final ads = <Ad>[];
  final threads = <ChatThread>[];
  final vaccinations = <Vaccination>[];
  final shareCodes = <ShareCode>[];
  final tickets = <SupportTicket>[];

  /// doctorId -> patients waiting for an earlier slot.
  final waitlist = <({String patientId, String doctorId, DateTime before})>[];

  /// Demo stand-in for the SMS provider: what would have been sent.
  final smsOutbox = <SmsLog>[];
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
  Appointment book(String patientId, String doctorId, DateTime start, {VisitType type = VisitType.clinic, String address = ''}) {
    final clash = appointments.any((a) => a.doctorId == doctorId && a.start == start && a.status != ApptStatus.cancelled);
    if (clash) throw StateError('الموعد ده اتحجز حالاً. اختر موعداً آخر');
    final d = doctor(doctorId);
    if (type == VisitType.home && d.homeFee == null) throw StateError('الطبيب لا يقدم كشفاً منزلياً');
    if (type == VisitType.phone && d.phoneFee == null) throw StateError('الطبيب لا يقدم استشارة تليفونية');
    if (type == VisitType.home && address.trim().isEmpty) throw StateError('اكتب العنوان للكشف المنزلي');
    final a = Appointment(id: _id('apt'), patientId: patientId, doctorId: doctorId, start: start, type: type, address: address.trim());
    appointments.add(a);
    _notify(patientId, 'تم تأكيد الحجز', '${type.label} مع ${d.name} ${_when(start)}');
    notifyListeners();
    return a;
  }

  /// Where the patient stands in today's queue: how many are still before them.
  ({int ahead, int waitMinutes, bool started})? queueOf(String appointmentId) {
    final a = appointments.firstWhere((x) => x.id == appointmentId);
    if (a.status != ApptStatus.booked || a.type != VisitType.clinic) return null;
    final now = DateTime.now();
    if (!_sameDay(a.start, now)) return null;
    final d = doctor(a.doctorId);
    final ahead = appointments
        .where((x) => x.doctorId == a.doctorId && _sameDay(x.start, now) && x.status == ApptStatus.booked && x.type == VisitType.clinic && x.start.isBefore(a.start))
        .length;
    final started = now.hour >= d.startHour;
    return (ahead: ahead, waitMinutes: ahead * d.slotMinutes, started: started);
  }

  // --------------------------------------------------------------- reviews

  /// Only a patient whose visit actually happened can rate it, once.
  void addReview(String appointmentId, String patientId, int stars, String text) {
    final a = appointments.firstWhere((x) => x.id == appointmentId);
    if (a.patientId != patientId) throw StateError('لا يمكنك تقييم زيارة ليست لك');
    if (a.status != ApptStatus.done) throw StateError('التقييم متاح بعد إتمام الزيارة فقط');
    if (reviews.any((r) => r.appointmentId == appointmentId)) throw StateError('قيّمت هذه الزيارة من قبل');
    if (stars < 1 || stars > 5) throw StateError('اختر من 1 إلى 5 نجوم');
    reviews.add(Review(appointmentId: appointmentId, patientId: patientId, doctorId: a.doctorId, stars: stars, text: text.trim(), at: DateTime.now()));
    notifyListeners();
  }

  bool reviewed(String appointmentId) => reviews.any((r) => r.appointmentId == appointmentId);

  ({double avg, int count}) ratingOf(String doctorId) {
    final rs = reviews.where((r) => r.doctorId == doctorId).toList();
    if (rs.isEmpty) return (avg: 0, count: 0);
    return (avg: rs.map((r) => r.stars).reduce((a, b) => a + b) / rs.length, count: rs.length);
  }

  List<Review> reviewsOf(String doctorId) => reviews.where((r) => r.doctorId == doctorId).toList()..sort((a, b) => b.at.compareTo(a.at));

  /// Search with sorting, as the patient sees it.
  List<Doctor> searchDoctors({String query = '', String? specialty, String? city, String sort = 'rating'}) {
    final q = query.trim();
    final list = doctors.values
        .where((d) => specialty == null || d.specialty == specialty)
        .where((d) => city == null || d.city == city)
        .where((d) => q.isEmpty || d.name.contains(q) || d.clinic.contains(q) || d.specialty.contains(q))
        .toList();
    final now = DateTime.now();
    int cmpNext(Doctor a, Doctor b) {
      final na = nextFree(a.id, now), nb = nextFree(b.id, now);
      if (na == null) return 1;
      if (nb == null) return -1;
      return na.compareTo(nb);
    }

    switch (sort) {
      case 'fee':
        list.sort((a, b) => a.fee.compareTo(b.fee));
      case 'soonest':
        list.sort(cmpNext);
      default:
        list.sort((a, b) => ratingOf(b.id).avg.compareTo(ratingOf(a.id).avg));
    }
    return list;
  }

  List<String> get cities => doctors.values.map((d) => d.city).toSet().toList()..sort();

  // ---------------------------------------------------------- smart search

  static const _specialtyWords = <String, List<String>>{
    'باطنة': ['باطنة', 'باطنه', 'باطني', 'معدة', 'معده', 'قولون', 'سكر', 'ضغط', 'كبد'],
    'أطفال وحديثي الولادة': ['أطفال', 'اطفال', 'طفل', 'ابني', 'بنتي', 'رضيع', 'مولود', 'عيل'],
    'قلب وأوعية دموية': ['قلب', 'صدر', 'خفقان', 'نهجان', 'شرايين'],
    'جلدية': ['جلدية', 'جلديه', 'جلد', 'حبوب', 'حب الشباب', 'حكة', 'هرش', 'أكزيما', 'اكزيما', 'شعر'],
  };
  // Words that describe a symptom rather than name a specialty.
  static const _symptomWords = {'معدة', 'معده', 'قولون', 'سكر', 'ضغط', 'كبد', 'ابني', 'بنتي', 'رضيع', 'مولود', 'عيل', 'صدر', 'خفقان', 'نهجان', 'حبوب', 'حب الشباب', 'حكة', 'هرش', 'شعر', 'سخونية', 'سخونيه', 'كحة', 'كحه'};

  /// Reads a sentence like «دكتور باطنة أقرب موعد في المنصورة».
  /// In the demo this runs on the phone with word rules; in production the
  /// same contract is served by a language model on the server.
  SearchIntent understand(String sentence) {
    final t = sentence.trim();
    final got = <String>[];
    String? specialty;
    var fromSymptom = false;
    outer:
    for (final e in _specialtyWords.entries) {
      for (final w in e.value) {
        if (t.contains(w)) {
          specialty = e.key;
          fromSymptom = _symptomWords.contains(w);
          break outer;
        }
      }
    }
    if (specialty == null && RegExp('سخون|كحة|كحه|برد|حرارة').hasMatch(t)) {
      specialty = RegExp('ابني|بنتي|طفل|عيل').hasMatch(t) ? 'أطفال وحديثي الولادة' : 'باطنة';
      fromSymptom = true;
    }
    if (specialty != null) got.add('التخصص: $specialty');
    String? city;
    for (final c in cities) {
      if (t.contains(c)) city = c;
    }
    if (city != null) got.add('المدينة: $city');
    var type = VisitType.clinic;
    if (RegExp('منزل|البيت|بيتي').hasMatch(t)) type = VisitType.home;
    if (RegExp('تليفون|تلفون|مكالمة|اونلاين|أونلاين').hasMatch(t)) type = VisitType.phone;
    if (type != VisitType.clinic) got.add(type.label);
    var sort = 'rating';
    if (RegExp('أقرب|اقرب|النهارده|النهاردة|بسرعة|حالا|حالاً|دلوقتي').hasMatch(t)) sort = 'soonest';
    if (RegExp('أرخص|ارخص|رخيص|سعر قليل').hasMatch(t)) sort = 'fee';
    got.add(switch (sort) { 'soonest' => 'الترتيب: أقرب موعد', 'fee' => 'الترتيب: الأرخص', _ => 'الترتيب: الأعلى تقييماً' });
    String? gender;
    if (RegExp('دكتورة|دكتوره|طبيبة').hasMatch(t)) gender = 'female';
    if (gender != null) got.add('طبيبة');
    OrderType? service;
    if (RegExp('أشعة|اشعة|اشعه|سونار|رنين|مقطعية|مقطعيه|إيكو|ايكو').hasMatch(t)) service = OrderType.radiology;
    if (RegExp('تحليل|تحاليل|معمل|عينة|عينه').hasMatch(t)) service = OrderType.lab;
    if (service != null) {
      got
        ..clear()
        ..add(service == OrderType.lab ? 'تحاليل' : 'أشعة');
      if (city != null) got.add('المدينة: $city');
      if (type == VisitType.home && service == OrderType.lab) got.add('سحب من البيت');
    }
    return SearchIntent(specialty: specialty, city: city, type: type, sort: sort, gender: gender, fromSymptom: fromSymptom, understood: got)..service = service;
  }

  List<Doctor> searchByIntent(SearchIntent i) => searchDoctors(specialty: i.specialty, city: i.city, sort: i.sort)
      .where((d) => i.gender == null || d.gender == i.gender)
      .where((d) => switch (i.type) { VisitType.clinic => true, VisitType.home => d.homeFee != null, VisitType.phone => d.phoneFee != null })
      .toList();

  // ------------------------------------------------------------------- ads

  /// Approved ads for the patient's governorate (or for everyone).
  List<Ad> adsFor(String? governorate) =>
      ads.where((a) => a.status == AdStatus.approved && (a.governorate == null || a.governorate == governorate)).toList();

  static final _bannedAdWords = RegExp('علاج نهائي|شفاء تام|مضمون|الأفضل في|أفضل دكتور|بدون روشتة|مضاد حيوي');

  Ad submitAd({required String ownerName, required String title, required String body, String? facilityId, String? doctorId, String? governorate}) {
    if (title.trim().isEmpty || body.trim().isEmpty) throw StateError('اكتب عنوان الإعلان ونصه');
    if (_bannedAdWords.hasMatch('$title $body')) {
      throw StateError('الإعلان فيه ادعاء علاجي أو دواء بروشتة، وده غير مسموح');
    }
    final a = Ad(id: _id('ad'), ownerName: ownerName, title: title.trim(), body: body.trim(), facilityId: facilityId, doctorId: doctorId, governorate: governorate);
    ads.add(a);
    notifyListeners();
    return a;
  }

  void reviewAd(String adId, bool approve, {String reason = ''}) {
    final a = ads.firstWhere((x) => x.id == adId);
    a.status = approve ? AdStatus.approved : AdStatus.rejected;
    a.rejectReason = approve ? null : reason;
    notifyListeners();
  }

  // --------------------------------------------------------------- consent

  /// The patient lets a doctor open their record for a limited time.
  void grantConsent(String patientId, String doctorId, {int days = 7}) {
    for (final c in consents.where((c) => c.patientId == patientId && c.doctorId == doctorId && c.active)) {
      c.revokedAt = DateTime.now();
    }
    final now = DateTime.now();
    consents.add(Consent(patientId: patientId, doctorId: doctorId, grantedAt: now, expiresAt: now.add(Duration(days: days))));
    notifyListeners();
  }

  void revokeConsent(String patientId, String doctorId) {
    for (final c in consents.where((c) => c.patientId == patientId && c.doctorId == doctorId && c.active)) {
      c.revokedAt = DateTime.now();
    }
    notifyListeners();
  }

  List<Consent> activeConsents(String patientId) => consents.where((c) => c.patientId == patientId && c.active).toList();

  /// Every time someone opens the record, the patient can see who and when.
  void logAccess(String patientId, String who, String what) {
    accessLog.add(AccessEntry(patientId: patientId, who: who, what: what, at: DateTime.now()));
  }

  List<AccessEntry> accessOf(String patientId) => accessLog.where((e) => e.patientId == patientId).toList()..sort((a, b) => b.at.compareTo(a.at));

  // --------------------------------------------------------- notifications

  void _notify(String patientId, String title, String body) {
    notifications.add(AppNotification(patientId: patientId, title: title, body: body, at: DateTime.now()));
  }

  List<AppNotification> notificationsOf(String patientId) =>
      notifications.where((n) => n.patientId == patientId).toList()..sort((a, b) => b.at.compareTo(a.at));

  int unreadOf(String patientId) => notifications.where((n) => n.patientId == patientId && !n.read).length;

  void markAllRead(String patientId) {
    for (final n in notifications.where((n) => n.patientId == patientId)) {
      n.read = true;
    }
    notifyListeners();
  }

  String _when(DateTime t) => '${t.day}/${t.month} الساعة ${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';

  // ---------------------------------------------------------------- family

  /// Adds a child or parent the account looks after. Their record is separate.
  PatientRec addFamilyMember(String accountPhone, {required String fullName, required DateTime birthDate, required String gender}) {
    final acc = accountByPhone(accountPhone)!;
    if (fullName.trim().split(RegExp(r'\s+')).length < 2) throw StateError('اكتب الاسم ثنائياً على الأقل');
    if (acc.familyIds.length >= 6) throw StateError('الحد الأقصى 6 أفراد');
    final p = createPatient(phone: accountPhone, fullName: fullName.trim(), birthDate: birthDate, gender: gender);
    acc.familyIds.add(p.id);
    notifyListeners();
    return p;
  }

  void switchProfile(String accountPhone, String patientId) {
    final acc = accountByPhone(accountPhone)!;
    if (patientId != acc.patientId && !acc.familyIds.contains(patientId)) throw StateError('هذا الملف ليس ضمن حسابك');
    acc.activePatientId = patientId == acc.patientId ? null : patientId;
    notifyListeners();
  }

  // ------------------------------------------------- refills and pharmacies

  /// A chronic patient asks the same doctor to renew a prescription.
  RefillRequest requestRefill(String rxId, String patientId) {
    final rx = prescriptions.firstWhere((r) => r.id == rxId);
    if (rx.patientId != patientId) throw StateError('الروشتة ليست لك');
    if (refills.any((r) => r.rxId == rxId && r.status == RefillStatus.pending)) throw StateError('طلبت التجديد بالفعل، في انتظار الطبيب');
    final r = RefillRequest(id: _id('rf'), rxId: rxId, patientId: patientId, doctorId: rx.doctorId, at: DateTime.now());
    refills.add(r);
    notifyListeners();
    return r;
  }

  List<RefillRequest> refillsForDoctor(String doctorId) =>
      refills.where((r) => r.doctorId == doctorId && r.status == RefillStatus.pending).toList();

  /// The doctor decides. Approving issues a new prescription with the same items.
  void decideRefill(String refillId, String doctorId, bool approve) {
    final r = refills.firstWhere((x) => x.id == refillId);
    if (r.doctorId != doctorId) throw StateError('الطلب ليس لك');
    if (r.status != RefillStatus.pending) throw StateError('تم الرد على الطلب');
    if (approve) {
      final old = prescriptions.firstWhere((x) => x.id == r.rxId);
      final now = DateTime.now();
      final rx = Prescription(
        id: _id('rx'),
        code: _code('RX'),
        patientId: r.patientId,
        doctorId: doctorId,
        issuedAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        items: [for (final i in old.items) i.copyFresh()],
        notes: 'تجديد للروشتة ${old.code}',
      );
      prescriptions.add(rx);
      r.newRxId = rx.id;
      r.status = RefillStatus.approved;
      _notify(r.patientId, 'تم تجديد الروشتة', 'وافق ${doctor(doctorId).name} على التجديد. الروشتة الجديدة ${rx.code}');
    } else {
      r.status = RefillStatus.declined;
      _notify(r.patientId, 'لم يوافق الطبيب على التجديد', 'احجز موعد متابعة مع ${doctor(doctorId).name}');
    }
    notifyListeners();
  }

  /// Pharmacies that report the prescription's medicines in stock come first.
  List<({Facility f, int available, int total})> pharmaciesFor(String rxId) {
    final rx = prescriptions.firstWhere((r) => r.id == rxId);
    final out = [
      for (final f in facilitiesOf(FacilityType.pharmacy))
        (f: f, available: rx.items.where((i) => f.stock.any((s) => i.name.startsWith(s))).length, total: rx.items.length),
    ];
    out.sort((a, b) => b.available.compareTo(a.available));
    return out;
  }

  /// Sends the prescription to a pharmacy to prepare it. Payment is at the pharmacy.
  PharmacyOrder sendToPharmacy(String rxId, String pharmacyId, {bool delivery = false, String address = ''}) {
    _expireOld();
    final rx = prescriptions.firstWhere((r) => r.id == rxId);
    if (rx.closed) throw StateError('الروشتة ${rx.status.label}');
    if (delivery && address.trim().isEmpty) throw StateError('اكتب عنوان التوصيل');
    if (pharmacyOrders.any((o) => o.rxId == rxId && o.status.index < PharmacyOrderStatus.done.index)) {
      throw StateError('الروشتة مرسلة بالفعل لصيدلية');
    }
    final o = PharmacyOrder(id: _id('po'), rxId: rxId, patientId: rx.patientId, pharmacyId: pharmacyId, delivery: delivery, address: address.trim(), at: DateTime.now());
    pharmacyOrders.add(o);
    notifyListeners();
    return o;
  }

  List<PharmacyOrder> pharmacyOrdersOf(String pharmacyId) =>
      pharmacyOrders.where((o) => o.pharmacyId == pharmacyId).toList()..sort((a, b) => b.at.compareTo(a.at));

  PharmacyOrder? pharmacyOrderOfRx(String rxId) {
    final l = pharmacyOrders.where((o) => o.rxId == rxId).toList();
    return l.isEmpty ? null : l.last;
  }

  void setPharmacyOrder(String id, PharmacyOrderStatus status) {
    final o = pharmacyOrders.firstWhere((x) => x.id == id);
    o.status = status;
    final rx = prescriptionById(o.rxId);
    _notify(o.patientId, 'طلب الصيدلية: ${status.label}', '${facility(o.pharmacyId).name} · ${rx == null ? 'صورة روشتة' : 'روشتة ${rx.code}'}');
    notifyListeners();
  }

  /// A paper prescription: the patient sends its photo to a pharmacy. The
  /// pharmacist reads it; nothing is dispensed without the original paper.
  PharmacyOrder sendPhotoToPharmacy(String patientId, String pharmacyId, List<int> photo, {bool delivery = false, String address = '', String note = ''}) {
    if (photo.isEmpty) throw StateError('اختر صورة الروشتة');
    if (delivery && address.trim().isEmpty) throw StateError('اكتب عنوان التوصيل');
    final o = PharmacyOrder(
      id: _id('po'), patientId: patientId, pharmacyId: pharmacyId, delivery: delivery, address: address.trim(),
      at: DateTime.now(), photo: photo, note: note.trim(),
    );
    pharmacyOrders.add(o);
    _notify(patientId, 'وصلت صورة الروشتة للصيدلية', facility(pharmacyId).name);
    notifyListeners();
    return o;
  }

  List<PharmacyOrder> pharmacyOrdersOfPatient(String patientId) =>
      pharmacyOrders.where((o) => o.patientId == patientId).toList()..sort((a, b) => b.at.compareTo(a.at));

  // -------------------------------------------------------------- messages

  /// A patient may write to a doctor for 14 days after a visit with them.
  bool mayMessageDoctor(String patientId, String doctorId) {
    final since = DateTime.now().subtract(const Duration(days: 14));
    return encounters.any((e) => e.patientId == patientId && e.doctorId == doctorId && e.at.isAfter(since));
  }

  ChatThread threadWith(String patientId, {String? doctorId, String? facilityId, String subject = ''}) {
    for (final t in threads) {
      if (t.patientId == patientId && t.doctorId == doctorId && t.facilityId == facilityId) return t;
    }
    final t = ChatThread(id: _id('th'), patientId: patientId, doctorId: doctorId, facilityId: facilityId, subject: subject);
    threads.add(t);
    return t;
  }

  void sendMessage(String threadId, String text, {required bool fromPatient}) {
    final t = threads.firstWhere((x) => x.id == threadId);
    if (text.trim().isEmpty) throw StateError('اكتب الرسالة');
    if (fromPatient && t.doctorId != null && !mayMessageDoctor(t.patientId, t.doctorId!)) {
      throw StateError('الرسائل متاحة 14 يوماً بعد الكشف. احجز متابعة');
    }
    t.messages.add(ChatMessage(fromPatient: fromPatient, text: text.trim(), at: DateTime.now()));
    if (!fromPatient) {
      _notify(t.patientId, 'رسالة جديدة', '${t.doctorId != null ? doctor(t.doctorId!).name : facility(t.facilityId!).name}: ${text.trim()}');
    }
    notifyListeners();
  }

  List<ChatThread> threadsOfPatient(String patientId) => threads.where((t) => t.patientId == patientId && t.messages.isNotEmpty).toList()
    ..sort((a, b) => b.lastAt.compareTo(a.lastAt));

  List<ChatThread> threadsOfDoctor(String doctorId) => threads.where((t) => t.doctorId == doctorId && t.messages.isNotEmpty).toList()
    ..sort((a, b) => b.lastAt.compareTo(a.lastAt));

  List<ChatThread> threadsOfFacility(String facilityId) => threads.where((t) => t.facilityId == facilityId && t.messages.isNotEmpty).toList()
    ..sort((a, b) => b.lastAt.compareTo(a.lastAt));

  int unansweredFor({String? doctorId, String? facilityId}) => threads
      .where((t) => (doctorId != null && t.doctorId == doctorId) || (facilityId != null && t.facilityId == facilityId))
      .where((t) => t.messages.isNotEmpty && t.messages.last.fromPatient)
      .length;

  // ------------------------------------------- reschedule, waitlist, reminders

  Appointment reschedule(String appointmentId, DateTime newStart) {
    final a = appointments.firstWhere((x) => x.id == appointmentId);
    if (a.status != ApptStatus.booked) throw StateError('لا يمكن تغيير موعد ${a.status == ApptStatus.done ? 'تم' : 'ملغي'}');
    final b = book(a.patientId, a.doctorId, newStart, type: a.type, address: a.address);
    cancelAppointment(a.id);
    return b;
  }

  /// Tells the patient when an earlier slot frees up with this doctor.
  void joinWaitlist(String patientId, String doctorId, DateTime before) {
    if (waitlist.any((w) => w.patientId == patientId && w.doctorId == doctorId)) throw StateError('أنت بالفعل في قائمة الانتظار');
    waitlist.add((patientId: patientId, doctorId: doctorId, before: before));
    notifyListeners();
  }

  bool onWaitlist(String patientId, String doctorId) => waitlist.any((w) => w.patientId == patientId && w.doctorId == doctorId);

  /// The day-before reminder; in production a push and an SMS.
  void remindTomorrow() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    for (final a in appointments.where((a) => a.status == ApptStatus.booked && _sameDay(a.start, tomorrow))) {
      final title = 'تذكير: موعدك بكرة';
      if (notifications.any((n) => n.patientId == a.patientId && n.title == title && n.body.contains(a.id))) continue;
      _notify(a.patientId, title, '${doctor(a.doctorId).name} ${_when(a.start)} · ${a.id}');
    }
  }

  void toggleFavorite(String accountPhone, String doctorId) {
    final f = accountByPhone(accountPhone)!.favoriteDoctors;
    if (!f.remove(doctorId)) f.add(doctorId);
    notifyListeners();
  }

  // ---------------------------------------------------- share code, vaccines

  /// A short code the patient gives any doctor to open the record for 24 hours.
  ShareCode createShareCode(String patientId) {
    final code = List.generate(6, (_) => _random.nextInt(10)).join();
    final c = ShareCode(code: code, patientId: patientId, expiresAt: DateTime.now().add(const Duration(hours: 24)));
    shareCodes.add(c);
    notifyListeners();
    return c;
  }

  /// The doctor types the code; it grants one day of access and can be used once.
  PatientRec openByShareCode(String doctorId, String code) {
    final c = shareCodes.where((x) => x.code == code.trim() && !x.used && x.expiresAt.isAfter(DateTime.now())).toList();
    if (c.isEmpty) throw StateError('الكود غير صحيح أو انتهت صلاحيته');
    c.first.used = true;
    grantConsent(c.first.patientId, doctorId, days: 1);
    logAccess(c.first.patientId, doctor(doctorId).name, 'فتح الملف بكود من المريض');
    return patient(c.first.patientId);
  }

  void addVaccination(String patientId, String name, DateTime date, {String place = ''}) {
    if (name.trim().isEmpty) throw StateError('اكتب اسم التطعيم');
    if (date.isAfter(DateTime.now())) throw StateError('التاريخ في المستقبل');
    vaccinations.add(Vaccination(patientId: patientId, name: name.trim(), date: date, place: place.trim()));
    notifyListeners();
  }

  List<Vaccination> vaccinationsOf(String patientId) =>
      vaccinations.where((v) => v.patientId == patientId).toList()..sort((a, b) => b.date.compareTo(a.date));

  SupportTicket openTicket(String patientId, String about, String text) {
    if (text.trim().length < 10) throw StateError('اكتب التفاصيل (10 أحرف على الأقل)');
    final t = SupportTicket(id: _id('tk'), patientId: patientId, about: about, text: text.trim(), at: DateTime.now());
    tickets.add(t);
    notifyListeners();
    return t;
  }

  // ------------------------------------------------------------- reminders

  MedReminder addReminder(String patientId, String name, List<int> hours, {String note = ''}) {
    if (name.trim().isEmpty) throw StateError('اكتب اسم الدواء');
    if (hours.isEmpty) throw StateError('اختر ميعاداً واحداً على الأقل');
    final r = MedReminder(id: _id('rem'), patientId: patientId, name: name.trim(), times: [...hours]..sort(), note: note.trim());
    reminders.add(r);
    notifyListeners();
    return r;
  }

  void removeReminder(String id) {
    reminders.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  static String doseKey(DateTime day, int hour) => '${day.year}-${day.month}-${day.day}-$hour';

  void toggleTaken(String reminderId, DateTime day, int hour) {
    final r = reminders.firstWhere((x) => x.id == reminderId);
    final k = doseKey(day, hour);
    if (!r.taken.remove(k)) r.taken.add(k);
    notifyListeners();
  }

  List<MedReminder> remindersOf(String patientId) => reminders.where((r) => r.patientId == patientId).toList();

  // ------------------------------------------------- patient's own entries

  ExternalRecord addExternalRecord(String patientId, {required String title, required String kind, required DateTime date, String note = '', List<int>? image}) {
    if (title.trim().isEmpty) throw StateError('اكتب عنواناً للتقرير');
    final r = ExternalRecord(id: _id('ext'), patientId: patientId, title: title.trim(), kind: kind, date: date, note: note.trim(), image: image);
    externalRecords.add(r);
    notifyListeners();
    return r;
  }

  void addVital(String patientId, VitalKind kind, double value, {double? value2, DateTime? at}) {
    final ok = switch (kind) {
      VitalKind.bloodPressure => value >= 60 && value <= 260 && value2 != null && value2 >= 30 && value2 <= 160 && value2 < value,
      VitalKind.sugar => value >= 20 && value <= 700,
      VitalKind.weight => value >= 1 && value <= 300,
    };
    if (!ok) throw StateError('القيمة غير منطقية، راجعها');
    vitals.add(Vital(patientId: patientId, kind: kind, value: value, value2: value2, at: at ?? DateTime.now()));
    notifyListeners();
  }

  List<Vital> vitalsOf(String patientId, VitalKind kind) =>
      vitals.where((v) => v.patientId == patientId && v.kind == kind).toList()..sort((a, b) => a.at.compareTo(b.at));

  void updateHealthCard(String patientId, {String? bloodType, String? emergencyName, String? emergencyPhone, String? insuranceCompany, String? insuranceNumber}) {
    final p = patient(patientId);
    if (bloodType != null) p.bloodType = bloodType;
    if (emergencyName != null) p.emergencyName = emergencyName.trim();
    if (emergencyPhone != null) p.emergencyPhone = emergencyPhone.trim();
    if (insuranceCompany != null) p.insuranceCompany = insuranceCompany.trim();
    if (insuranceNumber != null) p.insuranceNumber = insuranceNumber.trim();
    notifyListeners();
  }

  void cancelAppointment(String id) {
    final a = appointments.firstWhere((x) => x.id == id);
    a.status = ApptStatus.cancelled;
    for (final w in waitlist.where((w) => w.doctorId == a.doctorId && w.patientId != a.patientId && a.start.isBefore(w.before) && a.start.isAfter(DateTime.now()))) {
      _notify(w.patientId, 'فضي موعد أقرب', '${doctor(a.doctorId).name} ${_when(a.start)}. احجزه بسرعة قبل ما حد ياخده');
    }
    notifyListeners();
  }

  /// The doctor calls the next patient: the current one is done, the queue moves.
  void callNext(String doctorId) {
    final now = DateTime.now();
    final today = appointmentsOfDoctorOn(doctorId, now).where((a) => a.status == ApptStatus.booked && a.type == VisitType.clinic).toList();
    if (today.isEmpty) throw StateError('مفيش مرضى في الانتظار');
    final next = today.first;
    _notify(next.patientId, 'دورك دلوقتي', 'اتفضل على ${doctor(doctorId).name}');
    if (today.length > 1) _notify(today[1].patientId, 'دورك قرّب', 'إنت الجاي عند ${doctor(doctorId).name}');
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
      encounters.any((e) => e.doctorId == doctorId && e.patientId == patientId) ||
      consents.any((c) => c.doctorId == doctorId && c.patientId == patientId && c.active);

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
    _notify(o.patientId, 'نتيجتك جاهزة', '${o.tests.join('، ')} · ${facility(o.facilityId).name}');
    notifyListeners();
  }

  // ------------------------------------------- lab and radiology booking

  int _takenAt(String facilityId, DateTime t) => orders
      .where((o) => o.facilityId == facilityId && o.scheduledAt == t && !o.homeCollection && o.status != OrderStatus.cancelled)
      .length;

  /// The lab's or center's slots for one day; a slot is full when it reached its capacity.
  List<({DateTime at, bool free})> facilitySlots(String facilityId, DateTime day) {
    final f = facility(facilityId);
    if (day.weekday == DateTime.friday) return const [];
    final now = DateTime.now();
    final out = <({DateTime at, bool free})>[];
    var t = DateTime(day.year, day.month, day.day, f.openHour);
    final end = DateTime(day.year, day.month, day.day, f.closeHour);
    while (t.isBefore(end)) {
      if (t.isAfter(now)) out.add((at: t, free: _takenAt(facilityId, t) < f.perSlot));
      t = t.add(Duration(minutes: f.slotMinutes));
    }
    return out;
  }

  /// The first slot a patient can still book at this lab or center.
  DateTime? facilityNextFree(String facilityId) {
    final now = DateTime.now();
    for (var i = 0; i < 14; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      for (final s in facilitySlots(facilityId, day)) {
        if (s.free) return s.at;
      }
    }
    return null;
  }

  /// The patient books a test or a scan at a time, at the branch or (labs) at home.
  /// Works with or without a doctor's order: [orderId] attaches a time to an existing one.
  ServiceOrder bookFacility({
    required String patientId,
    required String facilityId,
    required DateTime at,
    List<String> tests = const [],
    String? orderId,
    bool home = false,
    String address = '',
  }) {
    final f = facility(facilityId);
    if (f.type == FacilityType.pharmacy) throw StateError('اختر معملاً أو مركز أشعة');
    if (home && !f.homeCollection) throw StateError('${f.name} لا يقدم سحب عينات من المنزل');
    if (home && address.trim().isEmpty) throw StateError('اكتب العنوان لسحب العينة من المنزل');
    if (!home && _takenAt(facilityId, at) >= f.perSlot) throw StateError('الموعد ده اكتمل. اختر موعداً آخر');
    if (!at.isAfter(DateTime.now())) throw StateError('اختر موعداً قادماً');
    ServiceOrder o;
    if (orderId != null) {
      final old = orders.firstWhere((x) => x.id == orderId);
      if (old.patientId != patientId) throw StateError('الطلب ليس لك');
      if (old.facilityId != facilityId) throw StateError('الطلب موجّه لجهة أخرى');
      o = old;
    } else {
      if (tests.isEmpty) throw StateError('اختر تحليلاً أو فحصاً واحداً على الأقل');
      o = ServiceOrder(
        id: _id('ord'),
        code: _code(f.type == FacilityType.lab ? 'LB' : 'RD'),
        type: f.type == FacilityType.lab ? OrderType.lab : OrderType.radiology,
        patientId: patientId,
        facilityId: facilityId,
        tests: tests,
        createdAt: DateTime.now(),
        homeCollection: home,
        address: address.trim(),
      );
      orders.add(o);
    }
    o
      ..homeCollection = home
      ..address = address.trim();
    final booked = o;
    booked
      ..scheduledAt = at
      ..status = OrderStatus.scheduled;
    _notify(patientId, 'تم حجز موعد ${f.type == FacilityType.lab ? 'التحليل' : 'الأشعة'}',
        '${f.name} ${_when(at)}${home ? ' · سحب من المنزل' : ''}');
    notifyListeners();
    return booked;
  }

  /// The lab looks up a patient who walked in: by phone number or by Patient ID.
  PatientRec? findPatient(String query) {
    final q = query.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (q.isEmpty) return null;
    for (final p in patients.values) {
      if (p.code.replaceAll('-', '') == q || p.code.replaceAll('-', '') == 'EG$q') return p;
    }
    final phone = _toIntl(query);
    if (phone == null) return null;
    // The account holder's own record, not a family member's who shares the number.
    for (final a in accounts) {
      if (a.phone == phone && a.patientId != null) return patient(a.patientId!);
    }
    for (final p in patients.values) {
      if (p.phone == phone) return p;
    }
    return null;
  }

  bool hasAccount(String phone) => accounts.any((a) => a.phone == phone && a.role == Role.patient);

  /// A person not on the app walks into the lab. The lab opens a record with
  /// the minimum (name, phone, birth date, sex) and an SMS invites them; when
  /// they first log in with that number, the record and its results are theirs.
  PatientRec registerWalkIn(String facilityId, {required String phone, required String fullName, required DateTime birthDate, required String gender}) {
    final intl = _toIntl(phone);
    if (intl == null) throw StateError('رقم الموبايل غير صحيح');
    if (fullName.trim().split(RegExp(r'\s+')).length < 2) throw StateError('اكتب الاسم ثنائياً على الأقل');
    if (findPatient(intl) != null) throw StateError('الرقم مسجل بالفعل، ابحث عنه');
    final p = createPatient(phone: intl, fullName: fullName.trim(), birthDate: birthDate, gender: gender);
    smsOutbox.add(SmsLog(
      phone: intl,
      text: '${facility(facilityId).name} فتح لك ملفاً طبياً برقم ${p.code}. حمّل التطبيق وادخل برقم موبايلك لتشوف نتيجتك.',
      at: DateTime.now(),
    ));
    notifyListeners();
    return p;
  }

  /// An order for a walk-in patient, created by the lab or center itself.
  ServiceOrder walkInOrder(String facilityId, String patientId, List<String> tests) {
    if (tests.isEmpty) throw StateError('اختر تحليلاً أو فحصاً واحداً على الأقل');
    final f = facility(facilityId);
    final o = _newOrder(f.type == FacilityType.lab ? OrderType.lab : OrderType.radiology, patientId, facilityId, tests, notes: 'حضر بنفسه للفرع');
    o
      ..status = OrderStatus.scheduled
      ..scheduledAt = DateTime.now();
    logAccess(patientId, f.name, 'فتح طلب ${o.code}');
    notifyListeners();
    return o;
  }

  /// A patient's record with no account yet becomes theirs when they log in with its number.
  void claimRecordFor(Account acc) {
    if (acc.patientId != null || acc.role != Role.patient) return;
    for (final p in patients.values) {
      final owned = accounts.any((a) => a.patientId == p.id || a.familyIds.contains(p.id));
      if (p.phone == acc.phone && !owned) {
        acc.patientId = p.id;
        return;
      }
    }
  }

  static String? _toIntl(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('0020')) d = d.substring(4);
    if (d.startsWith('20') && d.length == 12) d = d.substring(2);
    if (d.length == 10 && d.startsWith('1')) d = '0$d';
    if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(d)) return null;
    return '+2$d';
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
    for (final x in externalRecords.where((x) => x.patientId == patientId)) {
      out.add(TimelineEntry(at: x.date, kind: TimelineKind.external, title: x.title, subtitle: 'أضافه المريض · ${x.kind}', refId: x.id));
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
    for (final l in <List<Object>>[reviews, refills, pharmacyOrders, consents, accessLog, notifications, externalRecords, vitals, reminders, smsOutbox, ads, threads, vaccinations, shareCodes, tickets, waitlist]) {
      l.clear();
    }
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
