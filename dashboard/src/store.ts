import { DRUGS, LAB_PRICES, RAD_PRICES, seedState } from './seed';
import type {
  Account, Appointment, ApptStatus, DispenseAction, Doctor, Drug, Encounter, Order, OrderType, Patient, Prescription,
  Ad, PharmacyOrderStatus, ResultRow, RxItem, State, SubStatus, Thread, Vitals,
} from './types';
import { orderFlow, RX_STATUS } from './types';

const DAY = 86_400_000;

const BANNED_AD = /علاج نهائي|شفاء تام|مضمون|الأفضل في|أفضل دكتور|بدون روشتة|مضاد حيوي/;

export function toIntl(raw: string): string | null {
  let d = raw.replace(/[^0-9]/g, '');
  if (d.startsWith('0020')) d = d.slice(4);
  if (d.startsWith('20') && d.length === 12) d = d.slice(2);
  if (d.length === 10 && d.startsWith('1')) d = `0${d}`;
  return /^01[0125][0-9]{8}$/.test(d) ? `+2${d}` : null;
}
const ALPHABET = '23456789ABCDEFGHJKMNPQRSTVWXYZ';
const STORAGE_KEY = 'medical-dashboard-demo-v6';

/** A rule refused the action. The message is Arabic and safe to show. */
export class RuleError extends Error {}

/** Same format and check character as the server's Patient ID. */
export function makeCode(prefix: string, rnd: () => number = Math.random): string {
  let body = '';
  for (let i = 0; i < 7; i++) body += ALPHABET[Math.floor(rnd() * ALPHABET.length)];
  let sum = 0;
  for (let i = 0; i < body.length; i++) sum += ALPHABET.indexOf(body[i]) * (i + 2);
  const full = body + ALPHABET[sum % ALPHABET.length];
  return `${prefix}-${full.slice(0, 4)}-${full.slice(4)}`;
}

const norm = (code: string) => code.toUpperCase().replace(/[\s-]/g, '');
const dayStart = (ts: number) => {
  const d = new Date(ts);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
};

/**
 * All dashboard data and the rules that guard it. In the demo it is kept in the
 * viewer's browser; in production the same operations are server API calls.
 */
export class Store {
  state: State;
  current: Account | null = null;
  private listeners = new Set<() => void>();
  private version = 0;

  constructor(private persist = true, now = Date.now()) {
    this.state = (persist && this.load()) || seedState(now, (p) => makeCode(p));
  }

  // ------------------------------------------------------------ plumbing

  subscribe = (fn: () => void) => {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  };
  getVersion = () => this.version;

  private load(): State | null {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return null;
      const s = JSON.parse(raw) as State;
      return s.version === 6 ? s : null;
    } catch {
      return null;
    }
  }

  private save() {
    if (!this.persist) return;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(this.state));
    } catch {
      // Storage full or unavailable: the demo keeps working for this visit.
    }
  }

  private changed() {
    this.version++;
    this.save();
    this.listeners.forEach((fn) => fn());
  }

  private id(prefix: string) {
    return `${prefix}-${++this.state.seq}`;
  }

  private log(action: string, patientId?: string) {
    this.state.audit.unshift({ at: Date.now(), actor: this.current?.name ?? 'النظام', action, patientId });
    if (this.state.audit.length > 500) this.state.audit.length = 500;
  }

  reset() {
    const who = this.current?.id;
    this.state = seedState(Date.now(), (p) => makeCode(p));
    this.current = this.state.accounts.find((a) => a.id === who) ?? null;
    this.changed();
  }

  login(accountId: string) {
    this.current = this.state.accounts.find((a) => a.id === accountId) ?? null;
    if (this.current) this.log('تسجيل دخول للوحة');
    this.changed();
  }

  logout() {
    this.current = null;
    this.changed();
  }

  // ------------------------------------------------------------- lookups

  patient = (id: string): Patient => this.state.patients.find((p) => p.id === id)!;
  doctor = (id: string) => this.state.doctors.find((d) => d.id === id)!;
  facility = (id: string) => this.state.facilities.find((f) => f.id === id)!;
  rx = (id: string): Prescription | undefined => this.state.prescriptions.find((r) => r.id === id);
  order = (id: string): Order | undefined => this.state.orders.find((o) => o.id === id);
  drug = (id?: string): Drug | undefined => DRUGS.find((d) => d.id === id);

  age(p: Patient) {
    const b = new Date(p.birth);
    const n = new Date();
    let a = n.getFullYear() - b.getFullYear();
    if (n.getMonth() < b.getMonth() || (n.getMonth() === b.getMonth() && n.getDate() < b.getDate())) a--;
    return a;
  }

  // -------------------------------------------------------- doctor: access

  /**
   * A doctor sees a patient's file only through a relation (an appointment with
   * them, or a visit they recorded) or the patient's active consent. Never from the role alone.
   */
  doctorMayOpen(doctorId: string, patientId: string, now = Date.now()): boolean {
    const s = this.state;
    return (
      s.appointments.some((a) => a.doctorId === doctorId && a.patientId === patientId && a.status !== 'cancelled') ||
      s.encounters.some((e) => e.doctorId === doctorId && e.patientId === patientId) ||
      s.consents.some((c) => c.doctorId === doctorId && c.patientId === patientId && !c.revokedAt && c.expiresAt > now)
    );
  }

  findPatientByCode(code: string): Patient | undefined {
    const c = norm(code);
    return this.state.patients.find((p) => norm(p.code) === c || norm(p.code) === `EG${c}`);
  }

  /** In production the patient approves in their app; the demo records the approval at once. */
  grantConsentDemo(doctorId: string, patientId: string) {
    this.state.consents.push({ id: this.id('cns'), patientId, doctorId, scope: 'full', grantedAt: Date.now(), expiresAt: Date.now() + 30 * DAY });
    this.log('موافقة المريض على فتح ملفه (30 يوماً)', patientId);
    this.changed();
  }

  /** Records every time a doctor opens a file. */
  openFile(doctorId: string, patientId: string) {
    if (!this.doctorMayOpen(doctorId, patientId)) throw new RuleError('لا يوجد موعد أو موافقة من المريض تسمح بفتح ملفه');
    this.log('فتح الملف الطبي', patientId);
    this.changed();
  }

  // ------------------------------------------------------- appointments

  appointmentsOn(doctorId: string, day: number): Appointment[] {
    const d0 = dayStart(day);
    return this.state.appointments
      .filter((a) => a.doctorId === doctorId && a.start >= d0 && a.start < d0 + DAY && a.status !== 'cancelled')
      .sort((a, b) => a.start - b.start);
  }

  upcoming(doctorId: string, now = Date.now()): Appointment[] {
    const tomorrow = dayStart(now) + DAY;
    return this.state.appointments
      .filter((a) => a.doctorId === doctorId && a.start >= tomorrow && a.status === 'booked')
      .sort((a, b) => a.start - b.start);
  }

  // ------------------------------------------------------------ schedule

  /** Changes what patients can book. Existing appointments are kept. */
  updateSchedule(doctorId: string, patch: Partial<Pick<Doctor, 'startHour' | 'endHour' | 'slotMinutes' | 'offDays' | 'fee'>>) {
    const d = this.doctor(doctorId);
    const next = { ...d, ...patch };
    if (!(next.startHour >= 0 && next.endHour <= 24 && next.startHour < next.endHour)) throw new RuleError('ساعة النهاية لازم تكون بعد ساعة البداية');
    if (![10, 15, 20, 30, 45, 60].includes(next.slotMinutes)) throw new RuleError('مدة الكشف غير مدعومة');
    if (next.offDays.length >= 7) throw new RuleError('اختر يوم عمل واحد على الأقل');
    if (!(next.fee >= 0)) throw new RuleError('سعر الكشف غير صحيح');
    Object.assign(d, next);
    this.log('تحديث مواعيد العيادة');
    this.changed();
  }

  /**
   * Closes or reopens one date (a conference, an emergency). Closing cancels that
   * day's bookings; in production each patient is notified to rebook. Returns how many.
   */
  toggleDayOff(doctorId: string, day: number): number {
    const d = this.doctor(doctorId);
    const d0 = dayStart(day);
    let cancelled = 0;
    if (d.daysOff.includes(d0)) {
      d.daysOff = d.daysOff.filter((x) => x !== d0);
      this.log('إعادة فتح يوم في العيادة');
    } else {
      d.daysOff = [...d.daysOff, d0];
      for (const a of this.appointmentsOn(doctorId, d0)) {
        if (a.status === 'booked') {
          a.status = 'cancelled';
          cancelled++;
        }
      }
      this.log(`إغلاق يوم في العيادة${cancelled ? ` وإلغاء ${cancelled} حجز مع إشعار المرضى` : ''}`);
    }
    this.changed();
    return cancelled;
  }

  isWorkingDay(doctorId: string, day: number) {
    const d = this.doctor(doctorId);
    return !d.offDays.includes(new Date(day).getDay()) && !d.daysOff.includes(dayStart(day));
  }

  /** Free times a patient can book on one day: working hours, not taken, not past, not closed. */
  freeSlots(doctorId: string, day: number, now = Date.now()): number[] {
    if (!this.isWorkingDay(doctorId, day)) return [];
    const d = this.doctor(doctorId);
    const base = new Date(dayStart(day));
    const taken = new Set(this.state.appointments.filter((a) => a.doctorId === doctorId && a.status !== 'cancelled').map((a) => a.start));
    const out: number[] = [];
    for (let m = d.startHour * 60; m + d.slotMinutes <= d.endHour * 60; m += d.slotMinutes) {
      const t = new Date(base.getFullYear(), base.getMonth(), base.getDate(), 0, m).getTime();
      if (t > now && !taken.has(t) && !d.blocked?.includes(t)) out.push(t);
    }
    return out;
  }

  isBlocked(doctorId: string, t: number) {
    return !!this.doctor(doctorId).blocked?.includes(t);
  }

  /** Close or reopen one slot. A booked slot cannot be closed from here. */
  toggleSlot(doctorId: string, t: number): boolean {
    const d = this.doctor(doctorId);
    const list = d.blocked ?? [];
    if (list.includes(t)) {
      d.blocked = list.filter((x) => x !== t);
      this.log(`فتح موعد ${new Date(t).toLocaleString('ar-EG')}`);
      this.changed();
      return false;
    }
    if (t <= Date.now()) throw new RuleError('الموعد ده فات وقته');
    if (this.state.appointments.some((a) => a.doctorId === doctorId && a.start === t && a.status !== 'cancelled')) {
      throw new RuleError('الموعد ده محجوز لمريض. لو عايز تلغيه، كلّم المريض أو اقفل اليوم كله');
    }
    d.blocked = [...list, t];
    this.log(`قفل موعد ${new Date(t).toLocaleString('ar-EG')}`);
    this.changed();
    return true;
  }

  /** Close every free slot of a day, or reopen every closed one. */
  setDayBlocked(doctorId: string, slots: number[], close: boolean) {
    const d = this.doctor(doctorId);
    const taken = new Set(this.state.appointments.filter((a) => a.doctorId === doctorId && a.status !== 'cancelled').map((a) => a.start));
    const now = Date.now();
    const set = new Set(d.blocked ?? []);
    for (const t of slots) {
      if (close && t > now && !taken.has(t)) set.add(t);
      if (!close) set.delete(t);
    }
    d.blocked = [...set];
    this.changed();
  }

  /** Every slot of a day as the patient sees it: free, or already booked. Past slots are left out. */
  slotsView(doctorId: string, day: number, now = Date.now()): { at: number; free: boolean }[] {
    if (!this.isWorkingDay(doctorId, day)) return [];
    const d = this.doctor(doctorId);
    const base = new Date(dayStart(day));
    const free = new Set(this.freeSlots(doctorId, day, now));
    const out: { at: number; free: boolean }[] = [];
    for (let m = d.startHour * 60; m + d.slotMinutes <= d.endHour * 60; m += d.slotMinutes) {
      const t = new Date(base.getFullYear(), base.getMonth(), base.getDate(), 0, m).getTime();
      if (t > now) out.push({ at: t, free: free.has(t) });
    }
    return out;
  }

  /** The nearest free slot at or after a time, within the next 30 days. */
  nextFree(doctorId: string, from = Date.now()): number | undefined {
    for (let i = 0; i < 30; i++) {
      const day = dayStart(from) + i * DAY;
      const slot = this.freeSlots(doctorId, day).find((t) => t >= from);
      if (slot) return slot;
    }
    return undefined;
  }

  /**
   * A patient books a slot. If someone else took it a moment earlier, or the clinic
   * closed it, the booking is refused; the screen then offers the nearest free slot.
   */
  book(patientId: string, doctorId: string, start: number): Appointment {
    if (!this.freeSlots(doctorId, start).includes(start)) {
      throw new RuleError('الموعد ده اتحجز حالاً أو لم يعد متاحاً. اختر موعداً آخر');
    }
    const sameDay = this.appointmentsOn(doctorId, start).some((a) => a.patientId === patientId && (a.status === 'booked' || a.status === 'arrived'));
    if (sameDay) throw new RuleError('عندك حجز بالفعل مع نفس الطبيب في نفس اليوم');
    const a: Appointment = { id: this.id('apt'), patientId, doctorId, start, status: 'booked' };
    this.state.appointments.push(a);
    this.log('حجز موعد', patientId);
    this.changed();
    return a;
  }

  cancelByPatient(appointmentId: string, patientId: string) {
    const a = this.state.appointments.find((x) => x.id === appointmentId && x.patientId === patientId);
    if (!a || a.status !== 'booked') throw new RuleError('لا يمكن إلغاء هذا الموعد');
    a.status = 'cancelled';
    this.log('إلغاء حجز من المريض', patientId);
    this.changed();
  }

  setAppointmentStatus(id: string, status: ApptStatus) {
    const a = this.state.appointments.find((x) => x.id === id)!;
    a.status = status;
    this.log(`تغيير حالة موعد إلى ${status}`, a.patientId);
    this.changed();
  }

  // -------------------------------------------------------------- drugs

  searchDrugs(q: string): Drug[] {
    const s = q.trim().toLowerCase();
    if (!s) return [];
    return DRUGS.filter((d) => d.trade.toLowerCase().includes(s) || d.ingredient.toLowerCase().includes(s)).slice(0, 8);
  }

  /** Same active ingredient, strength and form. */
  alternatives(item: RxItem): Drug[] {
    if (item.manual || !item.drugId) return [];
    return DRUGS.filter((d) => d.id !== item.drugId && d.ingredient === item.ingredient && d.strength === item.strength && d.form === item.form);
  }

  /** Demo safety check: penicillin allergy against penicillin-family drugs, and direct ingredient matches. */
  allergyClash(patient: Patient, item: RxItem): string | null {
    const ing = item.ingredient.toLowerCase();
    for (const a of patient.allergies) {
      if (a.includes('بنسلين') && /amoxicillin|ampicillin|penicillin/.test(ing)) return a;
      if (a.includes('سلفا') && /sulfa|sulpha|sulfamethoxazole/.test(ing)) return a;
      if (ing && a.toLowerCase().includes(ing)) return a;
    }
    return null;
  }

  // ------------------------------------------------------------- visits

  finishVisit(v: {
    doctorId: string;
    patientId: string;
    appointmentId?: string;
    complaint: string;
    diagnosis: string;
    notes?: string;
    items: RxItem[];
    rxNotes?: string;
    labTests?: string[];
    labId?: string;
    radTests?: string[];
    radId?: string;
    vitals?: Vitals;
    followUpAfterDays?: number;
  }): Encounter {
    if (this.current?.role === 'assistant') throw new RuleError('الكشف والروشتة للطبيب فقط');
    if (!this.doctorMayOpen(v.doctorId, v.patientId)) throw new RuleError('لا يوجد موعد أو موافقة تسمح بفتح ملف هذا المريض');
    if (!v.diagnosis.trim()) throw new RuleError('اكتب التشخيص أولاً');
    if (v.items.some((i) => this.drug(i.drugId)?.controlled)) {
      throw new RuleError('الأدوية المخدرة والمؤثرات العقلية لا تُكتب إلكترونياً في هذه المرحلة');
    }
    const now = Date.now();
    let rxId: string | undefined;
    if (v.items.length) {
      const rx: Prescription = {
        id: this.id('rx'), code: makeCode('RX'), patientId: v.patientId, doctorId: v.doctorId, issuedAt: now,
        expiresAt: now + 7 * DAY, items: v.items.map((i) => ({ ...i, dispensed: 0 })), notes: v.rxNotes ?? '', status: 'fresh', events: [],
      };
      this.state.prescriptions.push(rx);
      rxId = rx.id;
    }
    const orderIds: string[] = [];
    if (v.labTests?.length && v.labId) orderIds.push(this.newOrder('lab', v.patientId, v.labId, v.labTests, v.doctorId).id);
    if (v.radTests?.length && v.radId) orderIds.push(this.newOrder('radiology', v.patientId, v.radId, v.radTests, v.doctorId).id);
    const e: Encounter = {
      id: this.id('enc'), patientId: v.patientId, doctorId: v.doctorId, at: now, complaint: v.complaint, diagnosis: v.diagnosis,
      notes: v.notes ?? '', rxId, orderIds, vitals: v.vitals,
    };
    if (v.followUpAfterDays) {
      const slot = this.nextFree(v.doctorId, now + v.followUpAfterDays * DAY);
      if (slot) {
        this.book(v.patientId, v.doctorId, slot);
        e.followUp = slot;
      }
    }
    this.state.encounters.push(e);
    if (v.appointmentId) {
      const a = this.state.appointments.find((x) => x.id === v.appointmentId);
      if (a) a.status = 'done';
    }
    this.log(rxId ? 'حفظ زيارة وإصدار روشتة' : 'حفظ زيارة', v.patientId);
    this.changed();
    return e;
  }

  cancelPrescription(rxId: string, doctorId: string) {
    const rx = this.rx(rxId)!;
    if (rx.doctorId !== doctorId) throw new RuleError('لا يمكنك إلغاء روشتة طبيب آخر');
    if (rx.items.some((i) => i.dispensed > 0)) throw new RuleError('صُرف جزء من الروشتة، لا يمكن إلغاؤها');
    rx.status = 'cancelled';
    this.log('إلغاء روشتة', rx.patientId);
    this.changed();
  }

  // ------------------------------------------------------ prescriptions

  private expireOld(now = Date.now()) {
    for (const rx of this.state.prescriptions) {
      if (['fresh', 'opened', 'partial'].includes(rx.status) && rx.expiresAt < now) rx.status = 'expired';
    }
  }

  isClosed = (rx: Prescription) => ['dispensed', 'expired', 'cancelled'].includes(rx.status);

  /** The pharmacy looks a prescription up by its code (typed, or read from the QR). */
  openByCode(raw: string, facilityId: string): Prescription | undefined {
    this.expireOld();
    const c = norm(raw);
    const rx = this.state.prescriptions.find((r) => norm(r.code) === c || norm(r.code) === `RX${c}`);
    if (!rx) return undefined;
    if (rx.status === 'fresh') {
      rx.status = 'opened';
      rx.events.push({ at: Date.now(), facilityId, by: this.current?.name ?? '', summary: 'فتحت الصيدلية الروشتة' });
    }
    this.log('فتح روشتة للصرف', rx.patientId);
    this.changed();
    return rx;
  }

  /**
   * Records what was given, line by line. Quantities beyond what remains, a substitute
   * the doctor did not allow, and any dispensing from a closed prescription are refused.
   */
  dispense(rxId: string, facilityId: string, actions: Record<number, DispenseAction>) {
    this.expireOld();
    const rx = this.rx(rxId);
    if (!rx) throw new RuleError('الروشتة غير موجودة');
    if (this.isClosed(rx)) throw new RuleError(`الروشتة ${RX_STATUS[rx.status]}، لا يمكن الصرف منها`);
    const entries = Object.entries(actions).map(([k, a]) => [Number(k), a] as const);
    for (const [i, a] of entries) {
      const item = rx.items[i];
      if (!item) throw new RuleError('سطر غير موجود في الروشتة');
      if (a.qty < 0 || a.qty > item.qty - item.dispensed) throw new RuleError(`الكمية أكبر من المتبقي لـ ${item.name}`);
      if (a.substitute && !item.substitution) throw new RuleError(`الطبيب لم يسمح ببديل لـ ${item.name}`);
    }
    const parts: string[] = [];
    for (const [i, a] of entries) {
      const item = rx.items[i];
      if (a.unavailable && a.qty === 0) {
        item.unavailable = true;
        parts.push(`${item.name}: غير متوفر`);
        continue;
      }
      if (a.qty === 0) continue;
      item.dispensed += a.qty;
      item.unavailable = false;
      if (a.substitute) item.dispensedAs = a.substitute;
      parts.push(`${a.substitute ?? item.name} × ${a.qty}`);
    }
    if (!parts.length) throw new RuleError('لم تحدد أي دواء للصرف');
    const all = rx.items.every((i) => i.dispensed >= i.qty);
    const any = rx.items.some((i) => i.dispensed > 0);
    rx.status = all ? 'dispensed' : any ? 'partial' : 'opened';
    rx.events.push({ at: Date.now(), facilityId, by: this.current?.name ?? '', summary: parts.join('، ') });
    this.log(all ? 'صرف روشتة بالكامل' : 'صرف جزئي لروشتة', rx.patientId);
    this.changed();
  }

  prescriptionsSeenBy(facilityId: string) {
    return this.state.prescriptions
      .filter((r) => r.events.some((e) => e.facilityId === facilityId))
      .sort((a, b) => b.issuedAt - a.issuedAt);
  }

  setStock(facilityId: string, drugId: string, available: boolean) {
    (this.state.stock[facilityId] ??= {})[drugId] = available;
    this.changed();
  }

  inStock = (facilityId: string, drugId: string) => this.state.stock[facilityId]?.[drugId] !== false;

  // ------------------------------------------------------------- orders

  private newOrder(type: OrderType, patientId: string, facilityId: string, tests: string[], doctorId?: string): Order {
    const o: Order = {
      id: this.id('ord'), code: makeCode(type === 'lab' ? 'LB' : 'RD'), type, patientId, doctorId, facilityId, tests,
      createdAt: Date.now(), status: 'fresh', images: [],
    };
    this.state.orders.push(o);
    return o;
  }

  ordersOf(facilityId: string) {
    return this.state.orders.filter((o) => o.facilityId === facilityId).sort((a, b) => b.createdAt - a.createdAt);
  }

  advanceOrder(id: string) {
    const o = this.order(id)!;
    const flow = orderFlow(o.type);
    const i = flow.indexOf(o.status);
    if (i < 0 || i >= flow.length - 2) throw new RuleError('أدخل النتيجة لإكمال الطلب');
    o.status = flow[i + 1];
    if (o.status === 'scheduled') o.scheduledAt = Date.now() + 2 * 3_600_000;
    this.log(`تحديث طلب ${o.code}`, o.patientId);
    this.changed();
  }

  cancelOrder(id: string) {
    const o = this.order(id)!;
    if (o.status === 'ready') throw new RuleError('الطلب مكتمل');
    o.status = 'cancelled';
    this.log(`إلغاء طلب ${o.code}`, o.patientId);
    this.changed();
  }

  /** A lab result is released only after a person at the lab has reviewed the values. */
  submitLabResult(id: string, rows: ResultRow[], opts: { images: string[]; aiAssisted: boolean; reviewed: boolean; critical?: boolean }) {
    const o = this.order(id)!;
    if (o.status === 'cancelled') throw new RuleError('الطلب ملغي');
    const clean = rows.filter((r) => r.test.trim() && r.value.trim());
    if (!clean.length) throw new RuleError('أدخل قيمة واحدة على الأقل');
    if (!opts.reviewed) throw new RuleError('راجع القيم مع الأصل وأكّد المراجعة قبل الإرسال');
    o.rows = clean;
    o.images = opts.images;
    o.aiAssisted = opts.aiAssisted;
    o.reviewedBy = this.current?.name;
    o.status = 'ready';
    o.resultAt = Date.now();
    this.log(`إصدار نتيجة ${o.code}${opts.aiAssisted ? ' (بمساعدة الذكاء الاصطناعي ومراجعة بشرية)' : ''}`, o.patientId);
    if (opts.critical && o.doctorId) {
      const flagged = clean.filter((r) => r.flag === 'high' || r.flag === 'low').map((r) => `${r.test} ${r.value} ${r.unit}`).join('، ');
      this.state.alerts.push({ id: this.id('al'), doctorId: o.doctorId, patientId: o.patientId, orderId: o.id, text: flagged || o.tests.join('، '), at: Date.now(), seen: false });
      this.log(`تنبيه نتيجة حرجة للطبيب ${o.code}`, o.patientId);
    }
    this.changed();
  }

  submitRadiologyReport(id: string, report: string, images: string[]) {
    const o = this.order(id)!;
    if (o.status === 'cancelled') throw new RuleError('الطلب ملغي');
    if (!report.trim()) throw new RuleError('اكتب التقرير أولاً');
    o.report = report.trim();
    o.images = images;
    o.reviewedBy = this.current?.name;
    o.status = 'ready';
    o.resultAt = Date.now();
    this.log(`إصدار تقرير أشعة ${o.code}`, o.patientId);
    this.changed();
  }

  /** Demo only: attach the illustrative images drawn for a seeded order. */
  attachDemoImages(id: string, images: string[]) {
    const o = this.order(id);
    if (!o) return;
    o.images = images;
    o.demoImages = false;
    this.changed();
  }

  // ----------------------------------------------------------- timeline

  timeline(patientId: string) {
    const s = this.state;
    const out: { at: number; kind: 'visit' | 'rx' | 'lab' | 'radiology'; title: string; detail: string; ref: string }[] = [];
    for (const e of s.encounters.filter((e) => e.patientId === patientId)) {
      out.push({ at: e.at, kind: 'visit', title: `زيارة: ${this.doctor(e.doctorId).name}`, detail: e.diagnosis, ref: e.id });
    }
    for (const r of s.prescriptions.filter((r) => r.patientId === patientId)) {
      out.push({ at: r.issuedAt, kind: 'rx', title: `روشتة ${r.code}`, detail: `${r.items.map((i) => i.name).join('، ')} · ${RX_STATUS[r.status]}`, ref: r.id });
    }
    for (const o of s.orders.filter((o) => o.patientId === patientId && o.status !== 'cancelled')) {
      out.push({ at: o.resultAt ?? o.createdAt, kind: o.type, title: o.tests.join('، '), detail: this.facility(o.facilityId).name, ref: o.id });
    }
    return out.sort((a, b) => b.at - a.at);
  }

  // ------------------------------------------------- walk-in patients

  /** At the lab's desk: find a patient by phone number or Patient ID. */
  findForDesk(q: string): Patient | undefined {
    const code = q.toUpperCase().replace(/[\s-]/g, '');
    const byCode = this.state.patients.find((p) => p.code.replace(/-/g, '') === code || p.code.replace(/-/g, '') === `EG${code}`);
    if (byCode) return byCode;
    const phone = toIntl(q);
    return phone ? this.state.patients.find((p) => p.phone === phone) : undefined;
  }

  hasApp(p: Patient) {
    return this.state.accounts.some((a) => a.patientId === p.id);
  }

  /**
   * Someone not on the platform walks in. The lab opens a record with the minimum
   * (name, phone, birth date, sex); an SMS gives them their Patient ID, and when they
   * first log in with that number the record and its results are theirs.
   */
  registerWalkIn(v: { phone: string; name: string; birth: string; gender: 'male' | 'female' }): Patient {
    const phone = toIntl(v.phone);
    if (!phone) throw new RuleError('رقم الموبايل غير صحيح');
    if (v.name.trim().split(/\s+/).length < 2) throw new RuleError('اكتب الاسم ثنائياً على الأقل');
    if (!v.birth) throw new RuleError('اختر تاريخ الميلاد');
    if (this.state.patients.some((p) => p.phone === phone)) throw new RuleError('الرقم مسجل بالفعل، ابحث عنه');
    const f = this.current?.facilityId ? this.facility(this.current.facilityId) : undefined;
    const p: Patient = {
      id: this.id('pat'), code: makeCode('EG'), name: v.name.trim(), birth: v.birth, gender: v.gender, phone,
      governorate: f?.governorate ?? '', allergies: [], chronic: [], surgeries: [], meds: [],
    };
    this.state.patients.push(p);
    this.state.sms.unshift({ phone, at: Date.now(), text: `${f?.name ?? 'المنصة'} فتح لك ملفاً طبياً برقم ${p.code}. حمّل التطبيق وادخل برقم موبايلك لتشوف نتيجتك.` });
    this.log('فتح ملف لمريض حضر للفرع', p.id);
    this.changed();
    return p;
  }

  walkInOrder(patientId: string, tests: string[]): Order {
    const f = this.facility(this.current!.facilityId!);
    if (!tests.length) throw new RuleError('اختر تحليلاً أو فحصاً واحداً على الأقل');
    const o: Order = {
      id: this.id('ord'), code: makeCode(f.type === 'lab' ? 'LB' : 'RD'), type: f.type === 'lab' ? 'lab' : 'radiology',
      patientId, facilityId: f.id, tests, createdAt: Date.now(), status: 'scheduled', scheduledAt: Date.now(), images: [], walkIn: true,
    };
    this.state.orders.push(o);
    this.log(`طلب لمريض في الفرع ${o.code}`, patientId);
    this.changed();
    return o;
  }

  // ------------------------------------------------------------ reviews

  ratingOf(doctorId: string) {
    const rs = this.state.reviews.filter((r) => r.doctorId === doctorId);
    return { avg: rs.length ? rs.reduce((a, r) => a + r.stars, 0) / rs.length : 0, count: rs.length };
  }

  reviewsOf(doctorId: string) {
    return this.state.reviews.filter((r) => r.doctorId === doctorId).sort((a, b) => b.at - a.at);
  }

  addReview(appointmentId: string, stars: number, text: string) {
    const a = this.state.appointments.find((x) => x.id === appointmentId);
    if (!a || a.patientId !== this.current?.patientId) throw new RuleError('لا يمكنك تقييم زيارة ليست لك');
    if (a.status !== 'done') throw new RuleError('التقييم متاح بعد إتمام الزيارة فقط');
    if (this.state.reviews.some((r) => r.appointmentId === appointmentId)) throw new RuleError('قيّمت هذه الزيارة من قبل');
    if (stars < 1 || stars > 5) throw new RuleError('اختر من 1 إلى 5 نجوم');
    this.state.reviews.push({ id: this.id('rv'), appointmentId, doctorId: a.doctorId, stars, text: text.trim(), at: Date.now() });
    this.changed();
  }

  // ---------------------------------------------------------------- ads

  submitAd(title: string, body: string, governorate?: string): Ad {
    if (!this.current) throw new RuleError('سجّل الدخول أولاً');
    if (!title.trim() || !body.trim()) throw new RuleError('اكتب عنوان الإعلان ونصه');
    if (BANNED_AD.test(`${title} ${body}`)) throw new RuleError('الإعلان فيه ادعاء علاجي أو دواء بروشتة، وده غير مسموح');
    const ad: Ad = { id: this.id('ad'), owner: this.current.id, ownerName: this.current.name, title: title.trim(), body: body.trim(), governorate, status: 'pending', submittedAt: Date.now() };
    this.state.ads.unshift(ad);
    this.log(`إعلان جديد للمراجعة: ${ad.title}`);
    this.changed();
    return ad;
  }

  reviewAd(id: string, approve: boolean, reason?: string) {
    const ad = this.state.ads.find((a) => a.id === id)!;
    if (!approve && !reason?.trim()) throw new RuleError('اكتب سبب الرفض ليصل للمعلن');
    ad.status = approve ? 'approved' : 'rejected';
    ad.reason = approve ? undefined : reason?.trim();
    this.log(`${approve ? 'قبول' : 'رفض'} إعلان: ${ad.title}`);
    this.changed();
  }

  adsFor(governorate?: string) {
    return this.state.ads.filter((a) => a.status === 'approved' && (!a.governorate || a.governorate === governorate));
  }

  // ------------------------------------------------------ clinic team

  assistantsOf(doctorId: string) {
    return this.state.accounts.filter((a) => a.role === 'assistant' && a.doctorId === doctorId);
  }

  /**
   * The doctor adds an assistant who runs the schedule and the waiting room.
   * The assistant logs in with their own phone; they never see diagnoses,
   * prescriptions or results, and every action is audited under their name.
   */
  addAssistant(doctorId: string, name: string, rawPhone: string): Account {
    if (this.current?.role !== 'doctor' || this.current.doctorId !== doctorId) throw new RuleError('الطبيب فقط يضيف مساعديه');
    const phone = toIntl(rawPhone);
    if (!phone) throw new RuleError('رقم الموبايل غير صحيح');
    if (name.trim().split(/\s+/).length < 2) throw new RuleError('اكتب الاسم ثنائياً على الأقل');
    if (this.state.accounts.some((a) => a.phone === phone)) throw new RuleError('الرقم ده مسجل بحساب تاني على المنصة');
    if (this.assistantsOf(doctorId).length >= 5) throw new RuleError('الحد الأقصى 5 مساعدين');
    const acc: Account = { id: this.id('acc'), phone, role: 'assistant', name: name.trim(), doctorId };
    this.state.accounts.push(acc);
    this.state.sms.unshift({ phone, at: Date.now(), text: `${this.doctor(doctorId).name} أضافك مساعداً في العيادة على المنصة. ادخل برقم موبايلك.` });
    this.log(`إضافة مساعد: ${acc.name}`);
    this.changed();
    return acc;
  }

  removeAssistant(accountId: string) {
    const acc = this.state.accounts.find((a) => a.id === accountId);
    if (!acc || acc.role !== 'assistant' || acc.doctorId !== this.current?.doctorId || this.current?.role !== 'doctor') throw new RuleError('الطبيب فقط يوقف مساعديه');
    this.state.accounts = this.state.accounts.filter((a) => a.id !== accountId);
    this.log(`إيقاف المساعد: ${acc.name}`);
    this.changed();
  }

  /** The assistant books on the phone for a patient (found or registered first). */
  bookForPatient(patientId: string, start: number): Appointment {
    const doctorId = this.current?.doctorId;
    if (!doctorId || (this.current?.role !== 'assistant' && this.current?.role !== 'doctor')) throw new RuleError('غير مسموح');
    return this.book(patientId, doctorId, start);
  }

  // ------------------------------------------------------ rx templates

  templatesOf(doctorId: string) {
    return this.state.templates.filter((t) => t.doctorId === doctorId);
  }

  saveTemplate(doctorId: string, name: string, items: RxItem[]) {
    if (!name.trim()) throw new RuleError('اكتب اسماً للقالب');
    if (!items.length) throw new RuleError('أضف أدوية أولاً');
    this.state.templates.push({ id: this.id('tpl'), doctorId, name: name.trim(), items: items.map((i) => ({ ...i, dispensed: 0 })) });
    this.changed();
  }

  deleteTemplate(id: string) {
    this.state.templates = this.state.templates.filter((t) => t.id !== id);
    this.changed();
  }

  // --------------------------------------------------- clinic queue

  /** Someone at the clinic without a booking: registered and put in today's queue. */
  clinicWalkIn(doctorId: string, patientId: string): Appointment {
    const a: Appointment = { id: this.id('apt'), patientId, doctorId, start: Date.now(), status: 'arrived' };
    this.state.appointments.push(a);
    this.log('مريض حضر العيادة بدون حجز', patientId);
    this.changed();
    return a;
  }

  /** Who is called next: the earliest arrived patient, else the earliest booked one. */
  nextInQueue(doctorId: string): Appointment | undefined {
    const today = this.appointmentsOn(doctorId, Date.now());
    return today.find((a) => a.status === 'arrived') ?? today.find((a) => a.status === 'booked');
  }

  // ------------------------------------------------------------ messages

  threadsFor(who: { doctorId?: string; facilityId?: string }) {
    return this.state.threads
      .filter((t) => (who.doctorId && t.doctorId === who.doctorId) || (who.facilityId && t.facilityId === who.facilityId))
      .sort((a, b) => (b.messages.at(-1)?.at ?? 0) - (a.messages.at(-1)?.at ?? 0));
  }

  unanswered(who: { doctorId?: string; facilityId?: string }) {
    return this.threadsFor(who).filter((t) => t.messages.at(-1)?.fromPatient).length;
  }

  reply(threadId: string, text: string) {
    const t = this.state.threads.find((x) => x.id === threadId) as Thread;
    if (!text.trim()) throw new RuleError('اكتب الرد');
    t.messages.push({ fromPatient: false, text: text.trim(), at: Date.now() });
    this.log('رد على رسالة مريض', t.patientId);
    this.changed();
  }

  // ------------------------------------------------- pharmacy orders

  pharmacyOrdersOf(facilityId: string) {
    return this.state.pharmacyOrders.filter((o) => o.facilityId === facilityId).sort((a, b) => b.at - a.at);
  }

  setPharmacyOrder(id: string, status: PharmacyOrderStatus) {
    const o = this.state.pharmacyOrders.find((x) => x.id === id)!;
    o.status = status;
    this.log(`تحديث طلب صيدلية: ${status}`, o.patientId);
    this.changed();
  }

  // ------------------------------------------- critical results, trends

  alertsFor(doctorId: string) {
    return this.state.alerts.filter((a) => a.doctorId === doctorId && !a.seen);
  }

  seeAlert(id: string) {
    this.state.alerts.find((a) => a.id === id)!.seen = true;
    this.changed();
  }

  /** Earlier values of the same test for this patient, newest first. */
  history(patientId: string, test: string, beforeOrderId: string) {
    const out: { value: string; unit: string; at: number }[] = [];
    for (const o of this.state.orders) {
      if (o.patientId !== patientId || o.id === beforeOrderId || !o.rows || !o.resultAt) continue;
      for (const r of o.rows) if (r.test.toLowerCase() === test.toLowerCase()) out.push({ value: r.value, unit: r.unit, at: o.resultAt });
    }
    return out.sort((a, b) => b.at - a.at);
  }

  // ------------------------------------------------------- prices

  priceOf(facilityId: string, test: string): { price: number; turnaround: string } {
    const own = this.state.priceList?.[facilityId]?.[test];
    if (own) return own;
    const lab = test in LAB_PRICES;
    return {
      price: lab ? LAB_PRICES[test] : (RAD_PRICES[test] ?? 0),
      turnaround: lab ? (['فيتامين د', 'هرمون الغدة الدرقية TSH'].includes(test) ? '24 ساعة' : 'نفس اليوم') : 'نفس اليوم',
    };
  }

  /** The lab or center sets its own prices; shown to patients, paid at the branch. */
  setPrices(facilityId: string, changes: Record<string, { price: number; turnaround: string }>) {
    for (const [test, v] of Object.entries(changes)) {
      if (!Number.isFinite(v.price) || v.price < 0) throw new RuleError(`سعر غير صحيح: ${test}`);
      if (v.price > 100_000) throw new RuleError(`السعر كبير جداً: ${test}`);
    }
    const list = (this.state.priceList ??= {});
    const mine = (list[facilityId] ??= {});
    for (const [test, v] of Object.entries(changes)) mine[test] = { price: Math.round(v.price), turnaround: v.turnaround };
    this.log(`تعديل أسعار (${Object.keys(changes).length})`);
    this.changed();
  }

  // ------------------------------------------------------- packages

  packagesOf(facilityId: string) {
    return this.state.packages.filter((p) => p.facilityId === facilityId);
  }

  addPackage(facilityId: string, name: string, tests: string[], price: number) {
    if (!name.trim()) throw new RuleError('اكتب اسم الباقة');
    if (tests.length < 2) throw new RuleError('الباقة لازم يكون فيها تحليلين على الأقل');
    if (!(price > 0)) throw new RuleError('اكتب سعراً صحيحاً');
    this.state.packages.push({ id: this.id('pk'), facilityId, name: name.trim(), tests, price: Math.round(price) });
    this.changed();
  }

  removePackage(id: string) {
    this.state.packages = this.state.packages.filter((p) => p.id !== id);
    this.changed();
  }

  // ---------------------------------------------------- share codes

  /** A code from the patient's app opens the record once, for one day. */
  openByShareCode(doctorId: string, code: string): Patient {
    const c = this.state.shareCodes.find((x) => x.code === code.trim() && !x.used && x.expiresAt > Date.now());
    if (!c) throw new RuleError('الكود غير صحيح أو انتهت صلاحيته');
    c.used = true;
    this.state.consents.push({ id: this.id('cns'), patientId: c.patientId, doctorId, scope: 'full', grantedAt: Date.now(), expiresAt: Date.now() + DAY });
    this.log('فتح الملف بكود من المريض', c.patientId);
    this.changed();
    return this.patient(c.patientId);
  }

  // -------------------------------------------------------------- admin

  decideApplication(id: string, approve: boolean, reason?: string) {
    const a = this.state.applications.find((x) => x.id === id)!;
    if (a.status !== 'pending') throw new RuleError('تم البت في هذا الطلب');
    if (!approve && !reason?.trim()) throw new RuleError('اكتب سبب الرفض ليصل لمقدم الطلب');
    a.status = approve ? 'approved' : 'rejected';
    a.decidedAt = Date.now();
    a.reason = approve ? undefined : reason?.trim();
    if (approve) {
      const plan = this.state.plans.find((p) => p.forKind === a.kind)!;
      this.state.subscriptions.push({
        id: this.id('sub'), subscriber: a.name, kind: a.kind, planId: plan.id, status: 'trial', since: Date.now(), renewsAt: Date.now() + plan.trialDays * DAY,
      });
    }
    this.log(`${approve ? 'قبول' : 'رفض'} طلب انضمام: ${a.name}`);
    this.changed();
  }

  /** No payments in the platform: the admin records a payment made outside it. */
  setSubscription(id: string, status: SubStatus) {
    const sub = this.state.subscriptions.find((x) => x.id === id)!;
    sub.status = status;
    if (status === 'active') sub.renewsAt = Math.max(sub.renewsAt, Date.now()) + 30 * DAY;
    this.log(`تحديث اشتراك ${sub.subscriber}: ${status}`);
    this.changed();
  }

  setComplaint(id: string, status: 'open' | 'in_progress' | 'closed') {
    this.state.complaints.find((c) => c.id === id)!.status = status;
    this.log('تحديث حالة شكوى');
    this.changed();
  }
}
