import { beforeEach, describe, expect, it } from 'vitest';
import { RuleError, Store, makeCode } from './store';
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
