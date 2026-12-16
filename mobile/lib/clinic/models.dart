/// Domain objects for appointments, visits, prescriptions and orders.
/// Shared by the demo implementation now and the server-backed one in phase 1.

enum Role { patient, doctor, pharmacy, lab, radiology }

extension RoleLabel on Role {
  String get label => switch (this) {
        Role.patient => 'مريض',
        Role.doctor => 'طبيب',
        Role.pharmacy => 'صيدلية',
        Role.lab => 'معمل تحاليل',
        Role.radiology => 'مركز أشعة',
      };
}

class Account {
  Account({required this.phone, required this.role, required this.displayName, this.patientId, this.doctorId, this.facilityId});
  final String phone; // +20...
  final Role role;
  final String displayName;
  String? patientId;
  final String? doctorId;
  final String? facilityId;

  /// Family members' profiles this account manages (children, parents).
  final List<String> familyIds = [];

  /// The profile the app is showing now: the account's own, or a family member's.
  String? activePatientId;

  final Set<String> favoriteDoctors = {};
}

class PatientRec {
  PatientRec({
    required this.id,
    required this.code,
    required this.fullName,
    required this.birthDate,
    required this.gender,
    required this.phone,
    this.governorate,
    List<String>? allergies,
    List<String>? chronic,
    List<String>? surgeries,
    List<String>? currentMeds,
    this.bloodType = '',
    this.emergencyName = '',
    this.emergencyPhone = '',
    this.insuranceCompany = '',
    this.insuranceNumber = '',
  })  : allergies = allergies ?? [],
        chronic = chronic ?? [],
        surgeries = surgeries ?? [],
        currentMeds = currentMeds ?? [];

  final String id;
  final String code;
  final String fullName;
  final DateTime birthDate;
  final String gender; // male | female
  final String phone;
  final String? governorate;
  final List<String> allergies;
  final List<String> chronic;
  final List<String> surgeries;
  final List<String> currentMeds;
  String bloodType;
  String emergencyName;
  String emergencyPhone;
  String insuranceCompany;
  String insuranceNumber;

  int get age {
    final now = DateTime.now();
    var a = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) a--;
    return a;
  }
}

class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.governorate,
    required this.city,
    required this.clinic,
    required this.address,
    required this.fee,
    this.slotMinutes = 20,
    this.workDays = const [DateTime.saturday, DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday],
    this.startHour = 17,
    this.endHour = 21,
    this.bio = '',
    this.homeFee,
    this.phoneFee,
    this.gender = 'male',
  });

  final String id;
  final String gender;
  final String name;
  final String specialty;
  final String governorate;
  final String city;
  final String clinic;
  final String address;
  final int fee; // shown only; payment happens at the clinic
  final int slotMinutes;
  final List<int> workDays;
  final int startHour;
  final int endHour;
  final String bio;

  /// Null when the doctor does not offer that kind of visit.
  final int? homeFee;
  final int? phoneFee;

  int feeFor(VisitType t) => switch (t) {
        VisitType.clinic => fee,
        VisitType.home => homeFee ?? fee,
        VisitType.phone => phoneFee ?? fee,
      };
}

enum VisitType { clinic, home, phone }

extension VisitTypeLabel on VisitType {
  String get label => switch (this) {
        VisitType.clinic => 'كشف في العيادة',
        VisitType.home => 'كشف منزلي',
        VisitType.phone => 'استشارة تليفونية',
      };
}

class Review {
  const Review({required this.appointmentId, required this.patientId, required this.doctorId, required this.stars, required this.text, required this.at});
  final String appointmentId;
  final String patientId;
  final String doctorId;
  final int stars;
  final String text;
  final DateTime at;
}

enum FacilityType { pharmacy, lab, radiology }

class Facility {
  const Facility({
    required this.id,
    required this.name,
    required this.type,
    required this.city,
    required this.address,
    required this.phone,
    this.openHour = 9,
    this.closeHour = 21,
    this.slotMinutes = 30,
    this.perSlot = 2,
    this.homeCollection = false,
    this.stock = const [],
    this.packages = const [],
    this.prices = const {},
  });
  final List<LabPackage> packages;

  /// Price of each test or scan, shown to the patient; paid at the branch.
  final Map<String, int> prices;
  final String id;
  final String name;
  final FacilityType type;
  final String city;
  final String address;
  final String phone;
  final int openHour;
  final int closeHour;
  final int slotMinutes;

  /// How many patients the lab or center can receive in one slot.
  final int perSlot;
  final bool homeCollection;

  /// Pharmacies only: trade names they report in stock (demo).
  final List<String> stock;
}

enum ApptStatus { booked, done, cancelled }

class Appointment {
  Appointment({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.start,
    this.status = ApptStatus.booked,
    this.type = VisitType.clinic,
    this.address = '',
  });
  final String id;
  final String patientId;
  final String doctorId;
  final DateTime start;
  ApptStatus status;
  final VisitType type;
  final String address;
}

class Encounter {
  Encounter({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.at,
    required this.complaint,
    required this.diagnosis,
    this.notes = '',
    this.rxId,
    List<String>? orderIds,
  }) : orderIds = orderIds ?? [];

  final String id;
  final String patientId;
  final String doctorId;
  final DateTime at;
  final String complaint;
  final String diagnosis;
  final String notes;
  final String? rxId;
  final List<String> orderIds;
}

class Drug {
  const Drug({required this.id, required this.trade, required this.ingredient, required this.strength, required this.form, this.controlled = false});
  final String id;
  final String trade;
  final String ingredient;
  final String strength;
  final String form;
  final bool controlled;

  String get title => '$trade $strength';
}

class RxItem {
  RxItem({
    this.drugId,
    required this.name,
    this.ingredient = '',
    this.strength = '',
    this.form = '',
    required this.dose,
    required this.frequency,
    required this.duration,
    this.instructions = '',
    this.substitutionAllowed = true,
    this.manual = false,
    this.quantity = 1,
  });

  final String? drugId;
  final String name;
  final String ingredient;
  final String strength;
  final String form;
  final String dose;
  final String frequency;
  final String duration;
  final String instructions;
  final bool substitutionAllowed;

  /// Written by hand: not in the drug database, so the pharmacy must check it.
  final bool manual;
  final int quantity; // packs

  int dispensedQty = 0;
  String? dispensedAs; // substitute name, when one was given
  bool unavailable = false;

  int get remaining => quantity - dispensedQty;

  /// The same line, not yet dispensed: used when a prescription is renewed.
  RxItem copyFresh() => RxItem(
        drugId: drugId, name: name, ingredient: ingredient, strength: strength, form: form, dose: dose,
        frequency: frequency, duration: duration, instructions: instructions,
        substitutionAllowed: substitutionAllowed, manual: manual, quantity: quantity,
      );
}

enum RxStatus { fresh, opened, partial, dispensed, expired, cancelled }

extension RxStatusLabel on RxStatus {
  String get label => switch (this) {
        RxStatus.fresh => 'جديدة',
        RxStatus.opened => 'تم فتحها',
        RxStatus.partial => 'صُرف جزء منها',
        RxStatus.dispensed => 'صُرفت بالكامل',
        RxStatus.expired => 'منتهية الصلاحية',
        RxStatus.cancelled => 'ملغاة',
      };
}

class DispenseEvent {
  const DispenseEvent({required this.at, required this.pharmacyId, required this.summary});
  final DateTime at;
  final String pharmacyId;
  final String summary;
}

class Prescription {
  Prescription({
    required this.id,
    required this.code,
    required this.patientId,
    required this.doctorId,
    required this.issuedAt,
    required this.expiresAt,
    required this.items,
    this.notes = '',
    this.status = RxStatus.fresh,
  });

  final String id;
  final String code;
  final String patientId;
  final String doctorId;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final List<RxItem> items;
  final String notes;
  RxStatus status;
  final List<DispenseEvent> events = [];

  bool get closed => status == RxStatus.dispensed || status == RxStatus.expired || status == RxStatus.cancelled;
}

/// What the pharmacist did with one line of a prescription.
class DispenseAction {
  const DispenseAction({this.qty = 0, this.substituteName, this.unavailable = false});
  final int qty;
  final String? substituteName;
  final bool unavailable;
}

enum OrderType { lab, radiology }

enum OrderStatus { fresh, accepted, scheduled, sampleTaken, inProgress, resultReady, completed, cancelled }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
        OrderStatus.fresh => 'جديد',
        OrderStatus.accepted => 'تم القبول',
        OrderStatus.scheduled => 'تم تحديد الموعد',
        OrderStatus.sampleTaken => 'تم سحب العينة',
        OrderStatus.inProgress => 'تحت التنفيذ',
        OrderStatus.resultReady => 'النتيجة جاهزة',
        OrderStatus.completed => 'مكتمل',
        OrderStatus.cancelled => 'ملغي',
      };
}

/// The steps a facility moves an order through, in order.
List<OrderStatus> orderFlow(OrderType type) => type == OrderType.lab
    ? const [OrderStatus.fresh, OrderStatus.accepted, OrderStatus.scheduled, OrderStatus.sampleTaken, OrderStatus.inProgress, OrderStatus.resultReady]
    : const [OrderStatus.fresh, OrderStatus.accepted, OrderStatus.scheduled, OrderStatus.inProgress, OrderStatus.resultReady];

class ServiceOrder {
  ServiceOrder({
    required this.id,
    required this.code,
    required this.type,
    required this.patientId,
    required this.facilityId,
    required this.tests,
    required this.createdAt,
    this.doctorId,
    this.notes = '',
    this.status = OrderStatus.fresh,
    this.homeCollection = false,
    this.address = '',
  });

  final String id;
  final String code;
  final OrderType type;
  bool homeCollection;
  String address;
  final String patientId;
  final String? doctorId; // null when the patient booked it directly
  final String facilityId;
  final List<String> tests;
  final DateTime createdAt;
  final String notes;
  OrderStatus status;
  DateTime? scheduledAt;
  String? resultText;
  DateTime? resultAt;
}

enum TimelineKind { visit, prescription, lab, radiology, external }

class TimelineEntry {
  const TimelineEntry({required this.at, required this.kind, required this.title, required this.subtitle, this.refId});
  final DateTime at;
  final TimelineKind kind;
  final String title;
  final String subtitle;
  final String? refId;
}


enum RefillStatus { pending, approved, declined }

/// A chronic patient asks their doctor to renew a prescription.
class RefillRequest {
  RefillRequest({required this.id, required this.rxId, required this.patientId, required this.doctorId, required this.at});
  final String id;
  final String rxId;
  final String patientId;
  final String doctorId;
  final DateTime at;
  RefillStatus status = RefillStatus.pending;
  String? newRxId;
}

enum PharmacyOrderStatus { sent, preparing, ready, outForDelivery, done, unavailable }

extension PharmacyOrderLabel on PharmacyOrderStatus {
  String get label => switch (this) {
        PharmacyOrderStatus.sent => 'أُرسلت للصيدلية',
        PharmacyOrderStatus.preparing => 'جاري التحضير',
        PharmacyOrderStatus.ready => 'جاهزة للاستلام',
        PharmacyOrderStatus.outForDelivery => 'خرجت للتوصيل',
        PharmacyOrderStatus.done => 'تم التسليم',
        PharmacyOrderStatus.unavailable => 'غير متوفرة',
      };
}

/// The patient sends a prescription to a pharmacy to prepare or deliver.
/// Payment is made to the pharmacy on pickup or delivery, never in the app.
class PharmacyOrder {
  PharmacyOrder({required this.id, this.rxId, required this.patientId, required this.pharmacyId, required this.delivery, required this.address, required this.at, this.photo, this.note = ''});
  final String id;

  /// Null when the patient sent a photo of a paper prescription instead.
  final String? rxId;
  final String patientId;
  final List<int>? photo;
  final String note;
  final String pharmacyId;
  final bool delivery;
  final String address;
  final DateTime at;
  PharmacyOrderStatus status = PharmacyOrderStatus.sent;
}

class Consent {
  Consent({required this.patientId, required this.doctorId, required this.grantedAt, required this.expiresAt});
  final String patientId;
  final String doctorId;
  final DateTime grantedAt;
  final DateTime expiresAt;
  DateTime? revokedAt;
  bool get active => revokedAt == null && expiresAt.isAfter(DateTime.now());
}

class AccessEntry {
  const AccessEntry({required this.patientId, required this.who, required this.what, required this.at});
  final String patientId;
  final String who;
  final String what;
  final DateTime at;
}

class AppNotification {
  AppNotification({required this.patientId, required this.title, required this.body, required this.at});
  final String patientId;
  final String title;
  final String body;
  final DateTime at;
  bool read = false;
}

/// An older report the patient adds to their own record (photo or notes).
class ExternalRecord {
  const ExternalRecord({required this.id, required this.patientId, required this.title, required this.kind, required this.date, this.note = '', this.image});
  final String id;
  final String patientId;
  final String title;
  final String kind;
  final DateTime date;
  final String note;
  final List<int>? image;
}

enum VitalKind { bloodPressure, sugar, weight }

extension VitalLabel on VitalKind {
  String get label => switch (this) {
        VitalKind.bloodPressure => 'الضغط',
        VitalKind.sugar => 'السكر',
        VitalKind.weight => 'الوزن',
      };
  String get unit => switch (this) {
        VitalKind.bloodPressure => 'مم زئبق',
        VitalKind.sugar => 'مجم/دل',
        VitalKind.weight => 'كجم',
      };
}

class Vital {
  const Vital({required this.patientId, required this.kind, required this.value, this.value2, required this.at});
  final String patientId;
  final VitalKind kind;
  final double value;
  final double? value2; // diastolic for blood pressure
  final DateTime at;
}

class MedReminder {
  MedReminder({required this.id, required this.patientId, required this.name, required this.times, this.note = ''});
  final String id;
  final String patientId;
  final String name;
  final List<int> times; // hours of the day
  final String note;
  final Set<String> taken = {}; // "yyyy-mm-dd-hh"
}

class SmsLog {
  const SmsLog({required this.phone, required this.text, required this.at});
  final String phone;
  final String text;
  final DateTime at;
}

enum AdStatus { pending, approved, rejected }

/// A provider's offer shown to patients. Always labelled as an ad, approved by
/// the platform first, and targeted by governorate only, never by medical data.
class Ad {
  Ad({required this.id, required this.ownerName, required this.title, required this.body, this.facilityId, this.doctorId, this.governorate, this.status = AdStatus.pending});
  final String id;
  final String ownerName;
  final String title;
  final String body;
  final String? facilityId;
  final String? doctorId;
  final String? governorate;
  AdStatus status;
  String? rejectReason;
}

/// What the smart search understood from the patient's sentence.
class SearchIntent {
  SearchIntent({this.specialty, this.city, this.type = VisitType.clinic, this.sort = 'rating', this.gender, this.fromSymptom = false, this.understood = const []});
  final String? specialty;
  final String? city;
  final VisitType type;
  final String sort;
  final String? gender; // male | female
  final bool fromSymptom;
  final List<String> understood;

  /// Set when the sentence asks for a lab test or a scan rather than a doctor.
  OrderType? service;
}

/// A conversation between a patient and a doctor (after a visit) or a pharmacy (about an order).
class ChatThread {
  ChatThread({required this.id, required this.patientId, this.doctorId, this.facilityId, required this.subject});
  final String id;
  final String patientId;
  final String? doctorId;
  final String? facilityId;
  final String subject;
  final List<ChatMessage> messages = [];
  DateTime get lastAt => messages.isEmpty ? DateTime(2000) : messages.last.at;
}

class ChatMessage {
  ChatMessage({required this.fromPatient, required this.text, required this.at});
  final bool fromPatient;
  final String text;
  final DateTime at;
  bool read = false;
}

class Vaccination {
  const Vaccination({required this.patientId, required this.name, required this.date, this.place = ''});
  final String patientId;
  final String name;
  final DateTime date;
  final String place;
}

class LabPackage {
  const LabPackage({required this.name, required this.tests, required this.price});
  final String name;
  final List<String> tests;
  final int price; // paid at the lab
}

class ShareCode {
  ShareCode({required this.code, required this.patientId, required this.expiresAt});
  final String code;
  final String patientId;
  final DateTime expiresAt;
  bool used = false;
}

class SupportTicket {
  SupportTicket({required this.id, required this.patientId, required this.about, required this.text, required this.at});
  final String id;
  final String patientId;
  final String about;
  final String text;
  final DateTime at;
  String status = 'مفتوحة';
}
