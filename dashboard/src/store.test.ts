import { beforeEach, describe, expect, it } from 'vitest';
import { RuleError, Store, makeCode } from './store';
import { understandByRules } from './ai';
import type { RxItem } from './types';

const item = (over: Partial<RxItem> = {}): RxItem => ({
  drugId: 'd1', name: 'Panadol 500mg', ingredient: 'Paracetamol', strength: '500mg', form: 'أقراص', dose: 'قرص',
  frequency: 'كل 8 ساعات', duration: '3 أيام', instructions: '', substitution: true, manual: false, qty: 2, dispensed: 0, ...over,
});

let s: Store;
beforeEach(() => {
  s = new Store(false);
  s.login('acc-doc1');
});

describe('codes', () => {
  it('have the EG/RX format with a check character', () => {
    for (let i = 0; i < 200; i++) expect(makeCode('RX')).toMatch(/^RX-[2-9A-Z]{4}-[2-9A-Z]{4}$/);
  });
});

describe('doctor access', () => {
  it('opens a file through an appointment, refuses otherwise, then allows after consent', () => {
    expect(s.doctorMayOpen('doc-1', 'pat-1')).toBe(true);
    expect(s.doctorMayOpen('doc-3', 'pat-1')).toBe(false);
    expect(() => s.openFile('doc-3', 'pat-1')).toThrow(RuleError);
    s.grantConsentDemo('doc-3', 'pat-1');
    expect(s.doctorMayOpen('doc-3', 'pat-1')).toBe(true);
    expect(s.state.audit[0].action).toMatch(/موافقة/);
  });

  it('finds a patient by Patient ID typed loosely', () => {
    const p = s.patient('pat-4');
    expect(s.findPatientByCode(p.code.toLowerCase().replace(/-/g, ''))?.id).toBe('pat-4');
  });
});

describe('visits and prescriptions', () => {
  it('warns about penicillin for a penicillin-allergic patient', () => {
    const p = s.patient('pat-1');
    expect(s.allergyClash(p, item({ drugId: 'd4', name: 'Augmentin 1g', ingredient: 'Amoxicillin + Clavulanic acid' }))).toBe('بنسلين');
    expect(s.allergyClash(p, item())).toBeNull();
  });

  it('refuses controlled drugs and a missing diagnosis', () => {
    expect(() => s.finishVisit({ doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', items: [item({ drugId: 'd20' })] })).toThrow(/المخدرة/);
    expect(() => s.finishVisit({ doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: ' ', items: [] })).toThrow(/التشخيص/);
  });

  it('issues the prescription and orders and closes the appointment', () => {
    const e = s.finishVisit({
      doctorId: 'doc-1', patientId: 'pat-2', appointmentId: 'apt-3', complaint: '', diagnosis: 'نزلة برد',
      items: [item()], labTests: ['سكر صائم'], labId: 'lab-1',
    });
    expect(s.rx(e.rxId!)!.status).toBe('fresh');
    expect(s.state.appointments.find((a) => a.id === 'apt-3')!.status).toBe('done');
    expect(s.order(e.orderIds[0])!.tests).toEqual(['سكر صائم']);
    expect(s.order(e.orderIds[0])!.facilityId).toBe('lab-1');
  });
});

describe('clinic schedule', () => {
  const nextWorkday = () => {
    const d = new Date();
    d.setDate(d.getDate() + 1);
    while (d.getDay() === 5) d.setDate(d.getDate() + 1);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  };

  it('offers slots from the working hours and slot length, minus booked ones', () => {
    const day = nextWorkday();
    expect(s.freeSlots('doc-1', day)).toHaveLength(12); // 17:00–21:00 every 20 min
    s.updateSchedule('doc-1', { startHour: 18, endHour: 20, slotMinutes: 30 });
    const slots = s.freeSlots('doc-1', day);
    expect(slots).toHaveLength(4);
    expect(new Date(slots[0]).getHours()).toBe(18);
  });

  it('a weekly day off or a closed date has no slots, and bad hours are refused', () => {
    const day = nextWorkday();
    s.toggleDayOff('doc-1', day);
    expect(s.freeSlots('doc-1', day)).toEqual([]);
    s.toggleDayOff('doc-1', day);
    expect(s.freeSlots('doc-1', day).length).toBeGreaterThan(0);
    s.updateSchedule('doc-1', { offDays: [5, new Date(day).getDay()] });
    expect(s.freeSlots('doc-1', day)).toEqual([]);
    expect(() => s.updateSchedule('doc-1', { startHour: 20, endHour: 18 })).toThrow(RuleError);
    expect(() => s.updateSchedule('doc-1', { offDays: [0, 1, 2, 3, 4, 5, 6] })).toThrow(RuleError);
  });
});

describe('patient booking', () => {
  const nextWorkday = () => {
    const d = new Date();
    d.setDate(d.getDate() + 1);
    while (d.getDay() === 5) d.setDate(d.getDate() + 1);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  };

  it('shows a booked slot as taken, refuses it, and suggests the nearest free one', () => {
    const day = nextWorkday();
    const [first, second] = s.freeSlots('doc-1', day);
    s.book('pat-5', 'doc-1', first);
    const view = s.slotsView('doc-1', day);
    expect(view.find((v) => v.at === first)!.free).toBe(false);
    expect(() => s.book('pat-2', 'doc-1', first)).toThrow(/اتحجز/);
    expect(s.nextFree('doc-1', first)).toBe(second);
  });

  it('refuses a second booking with the same doctor the same day, and lets the patient cancel', () => {
    const day = nextWorkday();
    const [a, b] = s.freeSlots('doc-1', day);
    const appt = s.book('pat-2', 'doc-1', a);
    expect(() => s.book('pat-2', 'doc-1', b)).toThrow(/نفس اليوم/);
    s.cancelByPatient(appt.id, 'pat-2');
    expect(s.freeSlots('doc-1', day)).toContain(a);
  });

  it('a closed day offers nothing and the suggestion skips to the next open day', () => {
    const day = nextWorkday();
    s.toggleDayOff('doc-1', day);
    expect(s.slotsView('doc-1', day)).toEqual([]);
    expect(s.nextFree('doc-1', day)! >= day + 86_400_000).toBe(true);
  });
});

describe('dispensing', () => {
  it('partial, then the rest at another pharmacy, never twice', () => {
    s.login('acc-ph1');
    const e = s.finishVisit({ doctorId: 'doc-1', patientId: 'pat-1', complaint: '', diagnosis: 'x', items: [item({ qty: 2 })] });
    const rx = s.openByCode(s.rx(e.rxId!)!.code.toLowerCase(), 'ph-1')!;
    expect(rx.status).toBe('opened');
    s.dispense(rx.id, 'ph-1', { 0: { qty: 1 } });
    expect(rx.status).toBe('partial');
    expect(() => s.dispense(rx.id, 'ph-2', { 0: { qty: 2 } })).toThrow(/أكبر/);
    s.dispense(rx.id, 'ph-2', { 0: { qty: 1 } });
    expect(rx.status).toBe('dispensed');
    expect(() => s.dispense(rx.id, 'ph-1', { 0: { qty: 1 } })).toThrow(RuleError);
  });

  it('refuses a substitute the doctor did not allow and lists permitted ones', () => {
    const rx = s.rx('rx-2')!;
    expect(() => s.dispense(rx.id, 'ph-1', { 1: { qty: 1, substitute: 'X' } })).toThrow(/لم يسمح/);
    expect(s.alternatives(rx.items[0]).map((d) => d.trade)).toEqual(['Abimol', 'Paramol']);
    expect(s.alternatives(rx.items[2])).toEqual([]); // manual line
  });

  it('expires old prescriptions', () => {
    const rx = s.rx('rx-2')!;
    rx.expiresAt = Date.now() - 1000;
    s.openByCode(rx.code, 'ph-1');
    expect(rx.status).toBe('expired');
  });
});

describe('lab and radiology', () => {
  it('moves an order step by step and requires review before releasing values', () => {
    s.login('acc-lab1');
    const o = s.order('ord-2')!;
    s.advanceOrder(o.id);
    s.advanceOrder(o.id);
    expect(o.scheduledAt).toBeDefined();
    s.advanceOrder(o.id);
    s.advanceOrder(o.id);
    expect(o.status).toBe('processing');
    expect(() => s.advanceOrder(o.id)).toThrow(RuleError);
    const rows = [{ test: 'Hemoglobin', value: '12.1', unit: 'g/dL', range: '12 – 16', flag: 'normal' as const }];
    expect(() => s.submitLabResult(o.id, rows, { images: [], aiAssisted: true, reviewed: false })).toThrow(/راجع/);
    s.submitLabResult(o.id, rows, { images: [], aiAssisted: true, reviewed: true });
    expect(o.status).toBe('ready');
    expect(o.reviewedBy).toBe('معمل النور للتحاليل');
    expect(s.state.audit[0].action).toMatch(/مراجعة بشرية/);
  });

  it('needs report text for radiology', () => {
    expect(() => s.submitRadiologyReport('ord-4', ' ', [])).toThrow(RuleError);
    s.submitRadiologyReport('ord-4', 'الرئتان سليمتان', []);
    expect(s.order('ord-4')!.status).toBe('ready');
  });
});

describe('admin', () => {
  it('approves with a trial subscription, and needs a reason to reject', () => {
    s.login('acc-admin');
    const before = s.state.subscriptions.length;
    s.decideApplication('app-1', true);
    expect(s.state.subscriptions.length).toBe(before + 1);
    expect(s.state.subscriptions.at(-1)!.status).toBe('trial');
    expect(() => s.decideApplication('app-2', false, '')).toThrow(/سبب/);
    s.decideApplication('app-2', false, 'الترخيص منتهي');
    expect(s.state.applications.find((a) => a.id === 'app-2')!.status).toBe('rejected');
    expect(() => s.decideApplication('app-2', true)).toThrow(RuleError);
  });
});

describe('competitor features', () => {
  it('walk-in: finds a patient by phone or code, registers a new one with an SMS, opens an order', () => {
    const s = new Store(false);
    s.login('acc-lab1');
    const p1 = s.findForDesk('01000000001')!;
    expect(p1.id).toBe('pat-1');
    expect(s.findForDesk(p1.code)!.id).toBe('pat-1');
    expect(s.findForDesk('01000000088')).toBeUndefined();
    expect(() => s.registerWalkIn({ phone: '01000000001', name: 'أحمد محمود', birth: '1980-01-01', gender: 'male' })).toThrow();
    const p = s.registerWalkIn({ phone: '01000000088', name: 'كريمة حسن علي', birth: '1980-01-01', gender: 'female' });
    expect(s.hasApp(p)).toBe(false);
    expect(s.state.sms[0].text).toContain(p.code);
    const o = s.walkInOrder(p.id, ['سكر صائم']);
    expect(o.walkIn).toBe(true);
    expect(o.status).toBe('scheduled');
  });

  it('ads need approval and refuse therapeutic claims', () => {
    const s = new Store(false);
    s.login('acc-lab1');
    expect(() => s.submitAd('علاج نهائي للسكر', 'تعال')).toThrow();
    const ad = s.submitAd('باقة الغدة', 'تحاليل الغدة', 'الدقهلية');
    expect(s.adsFor('الدقهلية')).not.toContain(ad);
    expect(() => s.reviewAd(ad.id, false)).toThrow();
    s.reviewAd(ad.id, true);
    expect(s.adsFor('الدقهلية')).toContain(ad);
    expect(s.adsFor('أسوان')).not.toContain(ad);
  });

  it('a review only after a visit that happened, once', () => {
    const s = new Store(false);
    s.login('acc-pat1');
    const a = s.state.appointments.find((x) => x.patientId === 'pat-1')!;
    a.status = 'booked';
    expect(() => s.addReview(a.id, 5, '')).toThrow();
    a.status = 'done';
    const before = s.ratingOf(a.doctorId).count;
    s.addReview(a.id, 4, 'كويس');
    expect(s.ratingOf(a.doctorId).count).toBe(before + 1);
    expect(() => s.addReview(a.id, 5, '')).toThrow();
  });

  it('search rules understand specialty, symptom, city and sort', () => {
    const sp = ['باطنة', 'أطفال وحديثي الولادة', 'قلب وأوعية دموية', 'جلدية'];
    const r = understandByRules('عايز دكتور باطنة أقرب موعد في المنصورة', sp, ['المنصورة', 'طنطا']);
    expect(r).toMatchObject({ specialty: 'باطنة', city: 'المنصورة', sort: 'soonest', from_symptom: false });
    expect(understandByRules('ابني عنده سخونية', sp, [])).toMatchObject({ specialty: 'أطفال وحديثي الولادة', from_symptom: true });
    expect(understandByRules('أرخص دكتور جلدية', sp, []).sort).toBe('fee');
  });
});

describe('second round', () => {
  it('templates, vitals and a follow-up booked at the end of the visit', () => {
    const s = new Store(false);
    s.login('acc-doc1');
    const before = s.state.appointments.length;
    s.saveTemplate('doc-1', 'برد', [s.templatesOf('doc-1')[0].items[0]]);
    expect(s.templatesOf('doc-1')).toHaveLength(2);
    const appt = s.state.appointments.find((a) => a.doctorId === 'doc-1' && a.status === 'booked')!;
    const e = s.finishVisit({ doctorId: 'doc-1', patientId: appt.patientId, appointmentId: appt.id, complaint: 'x', diagnosis: 'y', items: [], vitals: { bp: '130/85' }, followUpAfterDays: 14 });
    expect(e.vitals?.bp).toBe('130/85');
    expect(e.followUp).toBeGreaterThan(Date.now() + 13 * 86_400_000);
    expect(s.state.appointments.length).toBe(before + 1);
  });

  it('critical lab value alerts the requesting doctor', () => {
    const s = new Store(false);
    s.login('acc-lab1');
    const o = s.state.orders.find((x) => x.facilityId === 'lab-1' && x.status !== 'ready' && x.doctorId)!;
    s.submitLabResult(o.id, [{ test: 'Potassium', value: '6.8', unit: 'mmol/L', range: '3.5 – 5.1', flag: 'high' }], { images: [], aiAssisted: false, reviewed: true, critical: true });
    expect(s.alertsFor(o.doctorId!)).toHaveLength(1);
    expect(s.alertsFor(o.doctorId!)[0].text).toContain('6.8');
  });

  it('trend: the earlier HbA1c is found', () => {
    const s = new Store(false);
    expect(s.history('pat-1', 'HbA1c', 'ord-1')[0].value).toBe('8.3');
  });

  it('share code opens once; messages and pharmacy orders flow', () => {
    const s = new Store(false);
    s.login('acc-doc1');
    expect(s.doctorMayOpen('doc-1', 'pat-4')).toBe(false);
    s.openByShareCode('doc-1', '482913');
    expect(s.doctorMayOpen('doc-1', 'pat-4')).toBe(true);
    expect(() => s.openByShareCode('doc-1', '482913')).toThrow();
    expect(s.unanswered({ doctorId: 'doc-1' })).toBe(1);
    s.reply('th-1', 'كمّلي العلاج');
    expect(s.unanswered({ doctorId: 'doc-1' })).toBe(0);
    s.setPharmacyOrder('po-1', 'preparing');
    expect(s.pharmacyOrdersOf('ph-1').find((o) => o.id === 'po-1')!.status).toBe('preparing');
  });

  it('clinic walk-in joins the queue first', () => {
    const s = new Store(false);
    s.login('acc-doc1');
    const a = s.clinicWalkIn('doc-1', 'pat-5');
    expect(a.status).toBe('arrived');
    expect(s.nextInQueue('doc-1')!.status).toBe('arrived');
  });

  it('packages need two tests and a price', () => {
    const s = new Store(false);
    expect(() => s.addPackage('lab-1', 'x', ['سكر صائم'], 100)).toThrow();
    s.addPackage('lab-1', 'باقة الغدة', ['هرمون الغدة الدرقية TSH', 'فيتامين د'], 550);
    expect(s.packagesOf('lab-1')).toHaveLength(3);
  });
});

describe('closing single slots', () => {
  it('a closed slot disappears for patients, a booked one cannot be closed', () => {
    const s = new Store(false);
    s.login('acc-doc1');
    let day = Date.now() + 2 * 86_400_000;
    while (!s.isWorkingDay('doc-1', day)) day += 86_400_000;
    const [a, b] = s.freeSlots('doc-1', day);
    expect(s.toggleSlot('doc-1', a)).toBe(true);
    expect(s.freeSlots('doc-1', day)).not.toContain(a);
    expect(s.slotsView('doc-1', day).find((x) => x.at === a)!.free).toBe(false);
    expect(s.toggleSlot('doc-1', a)).toBe(false);
    expect(s.freeSlots('doc-1', day)).toContain(a);
    s.login('acc-pat1');
    s.book('pat-1', 'doc-1', b);
    expect(() => s.toggleSlot('doc-1', b)).toThrow();
  });
});

describe('price list', () => {
  it('a lab sets its own prices; others keep the defaults', () => {
    const s = new Store(false);
    const before = s.priceOf('lab-1', 'سكر صائم').price;
    s.setPrices('lab-1', { 'سكر صائم': { price: 55, turnaround: 'خلال ساعتين' } });
    expect(s.priceOf('lab-1', 'سكر صائم')).toEqual({ price: 55, turnaround: 'خلال ساعتين' });
    expect(s.priceOf('lab-2', 'سكر صائم').price).toBe(before);
    expect(() => s.setPrices('lab-1', { 'سكر صائم': { price: -1, turnaround: 'نفس اليوم' } })).toThrow();
    expect(s.priceOf('rad-1', 'إيكو على القلب').price).toBe(500);
  });
});

describe('clinic assistant', () => {
  it('the doctor adds an assistant who books and receives, but cannot write a visit', () => {
    const s = new Store(false);
    s.login('acc-doc1');
    const acc = s.addAssistant('doc-1', 'ريم سعيد', '01000000077');
    expect(s.assistantsOf('doc-1').map((a) => a.id)).toContain(acc.id);
    expect(() => s.addAssistant('doc-1', 'ريم سعيد', '01000000077')).toThrow();
    s.login('acc-asst1');
    expect(() => s.addAssistant('doc-1', 'حد تاني', '01000000078')).toThrow();
    let day = Date.now() + 86_400_000;
    while (!s.isWorkingDay('doc-1', day) || !s.freeSlots('doc-1', day).length) day += 86_400_000;
    const a = s.bookForPatient('pat-5', s.freeSlots('doc-1', day)[0]);
    expect(a.doctorId).toBe('doc-1');
    expect(() => s.finishVisit({ doctorId: 'doc-1', patientId: 'pat-5', appointmentId: a.id, complaint: 'x', diagnosis: 'y', items: [] })).toThrow();
    s.login('acc-doc1');
    s.removeAssistant(acc.id);
    expect(s.assistantsOf('doc-1').map((x) => x.id)).not.toContain(acc.id);
  });
});
