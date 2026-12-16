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
  });

  final String id;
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
}

enum FacilityType { pharmacy, lab, radiology }

class Facility {
  const Facility({required this.id, required this.name, required this.type, required this.city, required this.address, required this.phone});
  final String id;
  final String name;
  final FacilityType type;
  final String city;
  final String address;
  final String phone;
}

enum ApptStatus { booked, done, cancelled }

class Appointment {
  Appointment({required this.id, required this.patientId, required this.doctorId, required this.start, this.status = ApptStatus.booked});
  final String id;
  final String patientId;
  final String doctorId;
  final DateTime start;
  ApptStatus status;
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
  });

  final String id;
  final String code;
  final OrderType type;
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

enum TimelineKind { visit, prescription, lab, radiology }

class TimelineEntry {
  const TimelineEntry({required this.at, required this.kind, required this.title, required this.subtitle, this.refId});
  final DateTime at;
  final TimelineKind kind;
  final String title;
  final String subtitle;
  final String? refId;
}
