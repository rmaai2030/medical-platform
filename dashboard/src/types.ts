// Domain types for the providers' dashboard. Times are epoch milliseconds so the
// whole state can be saved as JSON.

export type Role = 'patient' | 'doctor' | 'assistant' | 'pharmacy' | 'lab' | 'radiology' | 'admin';

export const ROLE_LABEL: Record<Role, string> = {
  patient: 'مريض',
  doctor: 'طبيب',
  assistant: 'مساعد العيادة',
  pharmacy: 'صيدلية',
  lab: 'معمل تحاليل',
  radiology: 'مركز أشعة',
  admin: 'إدارة المنصة',
};

export interface Account {
  id: string;
  phone: string;
  role: Role;
  name: string;
  doctorId?: string;
  facilityId?: string;
  patientId?: string;
}

export interface Patient {
  id: string;
  code: string;
  name: string;
  birth: string; // YYYY-MM-DD
  gender: 'male' | 'female';
  phone: string;
  governorate: string;
  allergies: string[];
  chronic: string[];
  surgeries: string[];
  meds: string[];
}

export interface Doctor {
  id: string;
  name: string;
  specialty: string;
  governorate: string;
  city: string;
  clinic: string;
  address: string;
  fee: number;
  slotMinutes: number;
  startHour: number;
  endHour: number;
  offDays: number[]; // weekly days off: 0 = Sunday … 6 = Saturday (JS getDay)
  daysOff: number[]; // specific closed dates, as the start of that day (ms)
  blocked?: number[]; // single slots the doctor closed (start time, ms)
}

export type FacilityType = 'pharmacy' | 'lab' | 'radiology';

export interface Facility {
  id: string;
  name: string;
  type: FacilityType;
  governorate: string;
  city: string;
  address: string;
}

export type ApptStatus = 'booked' | 'arrived' | 'done' | 'cancelled' | 'no_show';

export interface Appointment {
  id: string;
  patientId: string;
  doctorId: string;
  start: number;
  status: ApptStatus;
}

export interface Consent {
  id: string;
  patientId: string;
  doctorId: string;
  scope: 'full';
  grantedAt: number;
  expiresAt: number;
  revokedAt?: number;
}

export interface Encounter {
  id: string;
  patientId: string;
  doctorId: string;
  at: number;
  complaint: string;
  diagnosis: string;
  notes: string;
  rxId?: string;
  orderIds: string[];
  vitals?: Vitals;
  followUp?: number; // start of the follow-up appointment booked at the end of the visit
}

export interface Vitals {
  bp?: string; // "130/85"
  pulse?: string;
  temp?: string;
  weight?: string;
}

export interface RxTemplate {
  id: string;
  doctorId: string;
  name: string;
  items: RxItem[];
}

export interface ChatMsg {
  fromPatient: boolean;
  text: string;
  at: number;
}

export interface Thread {
  id: string;
  patientId: string;
  doctorId?: string;
  facilityId?: string;
  messages: ChatMsg[];
}

export type PharmacyOrderStatus = 'sent' | 'preparing' | 'ready' | 'delivering' | 'done' | 'unavailable';

export interface PharmacyOrder {
  id: string;
  patientId: string;
  facilityId: string;
  rxId?: string; // absent: the patient sent a photo of a paper prescription
  photoNote?: string;
  delivery: boolean;
  address: string;
  at: number;
  status: PharmacyOrderStatus;
}

export interface Alert {
  id: string;
  doctorId: string;
  patientId: string;
  orderId: string;
  text: string;
  at: number;
  seen: boolean;
}

export interface LabPackage {
  id: string;
  facilityId: string;
  name: string;
  tests: string[];
  price: number;
}

export interface Drug {
  id: string;
  trade: string;
  ingredient: string;
  strength: string;
  form: string;
  controlled?: boolean;
}

export interface RxItem {
  drugId?: string;
  name: string;
  ingredient: string;
  strength: string;
  form: string;
  dose: string;
  frequency: string;
  duration: string;
  instructions: string;
  substitution: boolean;
  manual: boolean;
  qty: number;
  dispensed: number;
  dispensedAs?: string;
  unavailable?: boolean;
}

export type RxStatus = 'fresh' | 'opened' | 'partial' | 'dispensed' | 'expired' | 'cancelled';

export const RX_STATUS: Record<RxStatus, string> = {
  fresh: 'جديدة',
  opened: 'تم فتحها',
  partial: 'صُرف جزء منها',
  dispensed: 'صُرفت بالكامل',
  expired: 'منتهية الصلاحية',
  cancelled: 'ملغاة',
};

export interface DispenseEvent {
  at: number;
  facilityId: string;
  by: string;
  summary: string;
}

export interface Prescription {
  id: string;
  code: string;
  patientId: string;
  doctorId: string;
  issuedAt: number;
  expiresAt: number;
  items: RxItem[];
  notes: string;
  status: RxStatus;
  events: DispenseEvent[];
}

export interface DispenseAction {
  qty: number;
  substitute?: string;
  unavailable?: boolean;
}

export type OrderType = 'lab' | 'radiology';
export type OrderStatus = 'fresh' | 'accepted' | 'scheduled' | 'sample' | 'processing' | 'ready' | 'cancelled';

export const ORDER_STATUS: Record<OrderStatus, string> = {
  fresh: 'جديد',
  accepted: 'تم القبول',
  scheduled: 'تم تحديد الموعد',
  sample: 'تم سحب العينة',
  processing: 'تحت التنفيذ',
  ready: 'النتيجة جاهزة',
  cancelled: 'ملغي',
};

export function orderFlow(t: OrderType): OrderStatus[] {
  return t === 'lab'
    ? ['fresh', 'accepted', 'scheduled', 'sample', 'processing', 'ready']
    : ['fresh', 'accepted', 'scheduled', 'processing', 'ready'];
}

/** One structured lab value. */
export interface ResultRow {
  test: string;
  value: string;
  unit: string;
  range: string;
  flag: 'high' | 'low' | 'normal' | 'unknown';
}

export interface Order {
  id: string;
  code: string;
  type: OrderType;
  patientId: string;
  doctorId?: string;
  facilityId: string;
  tests: string[];
  createdAt: number;
  status: OrderStatus;
  scheduledAt?: number;
  /** Set when the patient walked into the branch without a booking. */
  walkIn?: boolean;
  /** Sample taken at the patient's home, at this address. */
  homeAddress?: string;
  rows?: ResultRow[];
  report?: string;
  images: string[]; // small JPEG data URLs (demo); files in object storage in production
  aiAssisted?: boolean;
  /** Demo only: draw illustrative images for this seeded order at startup. */
  demoImages?: boolean;
  reviewedBy?: string;
  resultAt?: number;
}

export type ApplicationStatus = 'pending' | 'approved' | 'rejected';

export interface ProviderApplication {
  id: string;
  kind: 'doctor' | FacilityType;
  name: string;
  detail: string; // specialty, or facility type
  governorate: string;
  city: string;
  licenseNo: string;
  documents: string[];
  submittedAt: number;
  status: ApplicationStatus;
  decidedAt?: number;
  reason?: string;
}

export interface Plan {
  id: string;
  forKind: 'doctor' | 'clinic' | FacilityType;
  name: string;
  monthly: number;
  yearly: number;
  trialDays: number;
}

export type SubStatus = 'trial' | 'active' | 'overdue' | 'cancelled';

export interface Subscription {
  id: string;
  subscriber: string;
  kind: Plan['forKind'];
  planId: string;
  status: SubStatus;
  since: number;
  renewsAt: number;
}

export interface Complaint {
  id: string;
  from: string;
  about: string;
  text: string;
  at: number;
  status: 'open' | 'in_progress' | 'closed';
}

export interface AuditEntry {
  at: number;
  actor: string;
  action: string;
  patientId?: string;
}

export type AdStatus = 'pending' | 'approved' | 'rejected';

/** A provider's offer. Labelled as an ad, approved first, targeted by governorate only. */
export interface Ad {
  id: string;
  owner: string; // account id
  ownerName: string;
  title: string;
  body: string;
  governorate?: string;
  status: AdStatus;
  submittedAt: number;
  reason?: string;
}

/** Only from a patient whose visit happened; one per appointment. */
export interface Review {
  id: string;
  appointmentId: string;
  doctorId: string;
  stars: number;
  text: string;
  at: number;
}

export interface SmsLog {
  phone: string;
  text: string;
  at: number;
}

export interface State {
  version: number;
  seq: number;
  accounts: Account[];
  patients: Patient[];
  doctors: Doctor[];
  facilities: Facility[];
  appointments: Appointment[];
  consents: Consent[];
  encounters: Encounter[];
  prescriptions: Prescription[];
  orders: Order[];
  stock: Record<string, Record<string, boolean>>; // facilityId -> drugId -> available
  applications: ProviderApplication[];
  plans: Plan[];
  subscriptions: Subscription[];
  complaints: Complaint[];
  audit: AuditEntry[];
  ads: Ad[];
  reviews: Review[];
  sms: SmsLog[];
  templates: RxTemplate[];
  threads: Thread[];
  pharmacyOrders: PharmacyOrder[];
  alerts: Alert[];
  packages: LabPackage[];
  shareCodes: { code: string; patientId: string; expiresAt: number; used: boolean }[];
  /** Each lab's or center's own prices and turnaround, by test name. Missing: the defaults. */
  priceList?: Record<string, Record<string, { price: number; turnaround: string }>>;
}
