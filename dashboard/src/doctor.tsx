import { useMemo, useState } from 'react';
import { DURATIONS, FREQUENCIES, LAB_TESTS, RADIOLOGY_TESTS } from './seed';
import type { Drug, Order, Patient, RxItem } from './types';
import { RX_STATUS } from './types';
import type { Page } from './App';
import { Bars, Chip, Empty, Info, Kpi, Modal, OrderChip, RxChip, fmtDate, fmtDay, fmtDayTime, fmtTime, guarded, toast, useStore } from './ui';

const APPT_LABEL = { booked: 'محجوز', arrived: 'وصل العيادة', done: 'تم الكشف', cancelled: 'ملغي', no_show: 'لم يحضر' } as const;
const APPT_TONE = { booked: 'info', arrived: 'warn', done: 'good', cancelled: 'bad', no_show: 'neutral' } as const;

export function doctorPages(): Page[] {
  return [
    { id: 'today', label: 'مواعيد اليوم', icon: 'calendar', render: () => <Today /> },
    { id: 'patients', label: 'المرضى', icon: 'users', render: () => <Patients /> },
    { id: 'rx', label: 'الروشتات', icon: 'rx', render: () => <Prescriptions /> },
    { id: 'orders', label: 'التحاليل والأشعة', icon: 'flask', render: () => <MyOrders /> },
    { id: 'reports', label: 'التقارير', icon: 'chart', render: () => <Reports /> },
  ];
}

function useDoctorId() {
  return useStore().current!.doctorId!;
}

// ------------------------------------------------------------------ today

function Today() {
  const store = useStore();
  const doctorId = useDoctorId();
  const d = store.doctor(doctorId);
  const [visit, setVisit] = useState<{ patientId: string; apptId?: string } | null>(null);
  const today = store.appointmentsOn(doctorId, Date.now());
  const upcoming = store.upcoming(doctorId);

  if (visit) return <Visit {...visit} onDone={() => setVisit(null)} />;

  const waiting = today.filter((a) => a.status === 'arrived').length;
  const done = today.filter((a) => a.status === 'done').length;
  return (
    <>
      <div className="spread">
        <div>
          <h1>أهلاً، {d.name}</h1>
          <p className="mute" style={{ margin: 0 }}>{d.specialty} · {d.clinic}، {d.city} · من {fmtTime(new Date().setHours(d.startHour, 0))} إلى {fmtTime(new Date().setHours(d.endHour, 0))}</p>
        </div>
      </div>
      <div className="kpis">
        <Kpi value={today.length} label="مواعيد اليوم" />
        <Kpi value={waiting} label="في الانتظار بالعيادة" />
        <Kpi value={done} label="تم الكشف" />
        <Kpi value={upcoming.length} label="حجوزات قادمة" />
      </div>
      <div className="card flat">
        <div className="spread" style={{ padding: '14px 16px' }}>
          <h2>قائمة اليوم ({fmtDay(Date.now())})</h2>
          <span className="mute small">اضغط على المريض لفتح الكشف</span>
        </div>
        {today.length === 0 && <p className="mute" style={{ padding: 16 }}>لا توجد مواعيد اليوم.</p>}
        {today.map((a) => {
          const p = store.patient(a.patientId);
          return (
            <div className="item" key={a.id} role="button" tabIndex={0}
              onClick={() => setVisit({ patientId: p.id, apptId: a.status === 'done' ? undefined : a.id })}
              onKeyDown={(e) => e.key === 'Enter' && setVisit({ patientId: p.id, apptId: a.status === 'done' ? undefined : a.id })}>
              <span className="time">{fmtTime(a.start)}</span>
              <span style={{ flex: 1 }}>
                <b>{p.name}</b>
                <span className="mute small"> · {store.age(p)} سنة{p.allergies.length ? ' · ' : ''}</span>
                {p.allergies.length > 0 && <Chip tone="bad">حساسية: {p.allergies.join('، ')}</Chip>}
              </span>
              <Chip tone={APPT_TONE[a.status]}>{APPT_LABEL[a.status]}</Chip>
              {a.status === 'booked' && (
                <button className="btn sm" onClick={(e) => { e.stopPropagation(); store.setAppointmentStatus(a.id, 'arrived'); }}>وصل</button>
              )}
            </div>
          );
        })}
      </div>
      {upcoming.length > 0 && (
        <div className="card flat">
          <h2 style={{ padding: '14px 16px' }}>الحجوزات القادمة</h2>
          {upcoming.slice(0, 6).map((a) => (
            <div className="item" key={a.id} style={{ cursor: 'default' }}>
              <span className="time">{fmtTime(a.start)}</span>
              <span style={{ flex: 1 }}><b>{store.patient(a.patientId).name}</b> <span className="mute small">· {fmtDay(a.start)}</span></span>
            </div>
          ))}
        </div>
      )}
    </>
  );
}

// ------------------------------------------------------------------ visit

function Visit({ patientId, apptId, onDone }: { patientId: string; apptId?: string; onDone: () => void }) {
  const store = useStore();
  const doctorId = useDoctorId();
  const p = store.patient(patientId);
  const [complaint, setComplaint] = useState('');
  const [diagnosis, setDiagnosis] = useState('');
  const [notes, setNotes] = useState('');
  const [items, setItems] = useState<RxItem[]>([]);
  const [rxNotes, setRxNotes] = useState('');
  const [labs, setLabs] = useState<string[]>([]);
  const [rads, setRads] = useState<string[]>([]);
  const [adding, setAdding] = useState(false);
  const [warning, setWarning] = useState<{ item: RxItem; allergy: string } | null>(null);
  const [opened] = useState(() => guarded(() => store.openFile(doctorId, patientId)));
  const labsList = store.state.facilities.filter((f) => f.type === 'lab');
  const radsList = store.state.facilities.filter((f) => f.type === 'radiology');
  const [labId, setLabId] = useState(labsList[0]?.id);
  const [radId, setRadId] = useState(radsList[0]?.id);

  if (!opened) {
    return <Empty>لا يوجد موعد أو موافقة من المريض تسمح بفتح ملفه. <button className="btn sm" onClick={onDone}>رجوع</button></Empty>;
  }

  const add = (item: RxItem) => {
    setAdding(false);
    const clash = store.allergyClash(p, item);
    if (clash) setWarning({ item, allergy: clash });
    else setItems((x) => [...x, item]);
  };

  const save = () => {
    let rxCode = '';
    const ok = guarded(() => {
      const e = store.finishVisit({ doctorId, patientId, appointmentId: apptId, complaint, diagnosis, notes, items, rxNotes, labTests: labs, labId, radTests: rads, radId });
      rxCode = e.rxId ? store.rx(e.rxId)!.code : '';
    });
    if (ok) {
      toast(rxCode ? `تم حفظ الكشف، والروشتة ${rxCode} وصلت للمريض` : 'تم حفظ الكشف');
      onDone();
    }
  };

  const toggle = (list: string[], set: (v: string[]) => void, t: string) => set(list.includes(t) ? list.filter((x) => x !== t) : [...list, t]);

  return (
    <>
      <div className="spread">
        <div>
          <button className="btn sm" onClick={onDone}>→ رجوع</button>
          <h1 style={{ marginTop: 10 }}>{p.name}</h1>
          <p className="mute" style={{ margin: 0 }}>{store.age(p)} سنة · {p.gender === 'male' ? 'ذكر' : 'أنثى'} · الرقم الطبي <span className="code">{p.code}</span></p>
        </div>
        <Chip tone="info">الوصول عبر {apptId ? 'موعد' : 'علاقة علاج أو موافقة'} · مُسجَّل في سجل التدقيق</Chip>
      </div>
      {p.allergies.length > 0 && <div className="alert bad">⚠ حساسية: {p.allergies.join('، ')}</div>}
      <div className="grid g2">
        <div className="stack">
          <div className="card stack">
            <h3>الكشف</h3>
            <label className="f">الشكوى<input value={complaint} onChange={(e) => setComplaint(e.target.value)} /></label>
            <label className="f">التشخيص<input value={diagnosis} onChange={(e) => setDiagnosis(e.target.value)} data-testid="diagnosis" /></label>
            <label className="f">ملاحظات المتابعة<textarea value={notes} onChange={(e) => setNotes(e.target.value)} style={{ minHeight: 70 }} /></label>
          </div>
          <div className="card stack">
            <div className="spread">
              <h3>الروشتة</h3>
              <button className="btn primary sm" onClick={() => setAdding(true)}>+ إضافة دواء</button>
            </div>
            {items.length === 0 && <p className="mute" style={{ margin: 0 }}>لم تضف أدوية بعد.</p>}
            {items.map((it, i) => (
              <div key={i} className="spread" style={{ borderBottom: '1px solid var(--line)', paddingBottom: 8 }}>
                <div>
                  <b className="ltr">{it.name}</b> {it.manual && <Chip tone="warn">يدوي</Chip>} {!it.substitution && <Chip tone="warn">بدون بديل</Chip>}
                  <div className="small mute">{it.dose} · {it.frequency} · {it.duration}{it.instructions ? ` · ${it.instructions}` : ''} · الكمية {it.qty}</div>
                </div>
                <button className="btn sm danger" onClick={() => setItems(items.filter((_, k) => k !== i))}>حذف</button>
              </div>
            ))}
            {items.length > 0 && <label className="f">ملاحظات للصيدلي أو المريض<input value={rxNotes} onChange={(e) => setRxNotes(e.target.value)} /></label>}
          </div>
          <div className="card stack">
            <h3>طلب تحاليل</h3>
            <div className="row">{LAB_TESTS.map((t) => <label key={t} className="check"><input type="checkbox" checked={labs.includes(t)} onChange={() => toggle(labs, setLabs, t)} />{t}</label>)}</div>
            {labs.length > 0 && <label className="f">المعمل<select value={labId} onChange={(e) => setLabId(e.target.value)}>{labsList.map((f) => <option key={f.id} value={f.id}>{f.name} – {f.city}</option>)}</select></label>}
            <h3>طلب أشعة</h3>
            <div className="row">{RADIOLOGY_TESTS.map((t) => <label key={t} className="check"><input type="checkbox" checked={rads.includes(t)} onChange={() => toggle(rads, setRads, t)} />{t}</label>)}</div>
            {rads.length > 0 && <label className="f">مركز الأشعة<select value={radId} onChange={(e) => setRadId(e.target.value)}>{radsList.map((f) => <option key={f.id} value={f.id}>{f.name} – {f.city}</option>)}</select></label>}
          </div>
          <button className="btn primary" style={{ minHeight: 54 }} onClick={save}>حفظ الكشف وإرسال الروشتة والطلبات</button>
        </div>
        <div className="stack">
          <PatientSummary p={p} />
          <LatestResults patientId={p.id} />
          <div className="card stack">
            <h3>السجل الطبي</h3>
            <Timeline patientId={p.id} />
          </div>
        </div>
      </div>
      {adding && <DrugPicker onClose={() => setAdding(false)} onAdd={add} />}
      {warning && (
        <Modal title="تنبيه حساسية" onClose={() => setWarning(null)}>
          <div className="alert bad">المريض عنده حساسية من {warning.allergy}، و{warning.item.name} ممكن يسبب نفس الحساسية.</div>
          <div className="row">
            <button className="btn primary" onClick={() => setWarning(null)}>إلغاء الدواء</button>
            <button className="btn danger" onClick={() => { setItems((x) => [...x, warning.item]); setWarning(null); }}>إضافته رغم التنبيه</button>
          </div>
        </Modal>
      )}
    </>
  );
}

export function PatientSummary({ p }: { p: Patient }) {
  const list = (l: string[]) => (l.length ? l.join('، ') : 'لا يوجد');
  return (
    <div className="card stack" style={{ gap: 4 }}>
      <h3>البيانات الطبية</h3>
      <Info label="الحساسية">{list(p.allergies)}</Info>
      <Info label="أمراض مزمنة">{list(p.chronic)}</Info>
      <Info label="عمليات سابقة">{list(p.surgeries)}</Info>
      <Info label="أدوية حالية"><span className="ltr">{list(p.meds)}</span></Info>
    </div>
  );
}

function LatestResults({ patientId }: { patientId: string }) {
  const store = useStore();
  const ready = store.state.orders.filter((o) => o.patientId === patientId && o.status === 'ready').sort((a, b) => (b.resultAt ?? 0) - (a.resultAt ?? 0));
  if (!ready.length) return null;
  return (
    <div className="card stack">
      <h3>آخر النتائج</h3>
      {ready.slice(0, 2).map((o) => <ResultView key={o.id} o={o} />)}
    </div>
  );
}

export function ResultView({ o }: { o: Order }) {
  const store = useStore();
  return (
    <div className="stack" style={{ gap: 6 }}>
      <div className="spread">
        <b>{o.tests.join('، ')}</b>
        <span className="small mute">{store.facility(o.facilityId).name} · {o.resultAt ? fmtDate(o.resultAt) : ''}</span>
      </div>
      {o.rows && (
        <div className="scroll">
          <table>
            <thead><tr><th>التحليل</th><th>النتيجة</th><th>المعدل الطبيعي</th></tr></thead>
            <tbody>
              {o.rows.map((r, i) => (
                <tr key={i}>
                  <td className="ltr">{r.test}</td>
                  <td><b className="ltr">{r.value} {r.unit}</b> {r.flag === 'high' && <Chip tone="bad">مرتفع</Chip>}{r.flag === 'low' && <Chip tone="warn">منخفض</Chip>}</td>
                  <td className="ltr mute">{r.range}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {o.report && <p style={{ margin: 0, whiteSpace: 'pre-wrap' }}>{o.report}</p>}
      {o.images.length > 0 && <div className="row">{o.images.map((src, i) => <img key={i} src={src} className="thumb" alt={`صورة مرفقة ${i + 1}`} />)}</div>}
      {o.aiAssisted && <span className="small mute">القيم استُخرجت بالذكاء الاصطناعي وراجعها {o.reviewedBy}.</span>}
    </div>
  );
}

export function Timeline({ patientId }: { patientId: string }) {
  const store = useStore();
  const items = store.timeline(patientId);
  if (!items.length) return <p className="mute">لا يوجد سجل بعد.</p>;
  const kind = { visit: 'زيارة', rx: 'روشتة', lab: 'تحاليل', radiology: 'أشعة' } as const;
  return (
    <div className="tl">
      {items.map((e) => (
        <div className="e" key={e.kind + e.ref}>
          <div><Chip tone="info">{kind[e.kind]}</Chip> <b>{e.title}</b></div>
          <div className="small">{e.detail}</div>
          <div className="small mute">{fmtDate(e.at)}</div>
        </div>
      ))}
    </div>
  );
}

// --------------------------------------------------------------- drug picker

function DrugPicker({ onClose, onAdd }: { onClose: () => void; onAdd: (i: RxItem) => void }) {
  const store = useStore();
  const [q, setQ] = useState('');
  const [drug, setDrug] = useState<Drug | null>(null);
  const [manual, setManual] = useState(false);
  const [mName, setMName] = useState('');
  const [mIng, setMIng] = useState('');
  const [mStr, setMStr] = useState('');
  const [dose, setDose] = useState('قرص');
  const [freq, setFreq] = useState(FREQUENCIES[1]);
  const [dur, setDur] = useState(DURATIONS[2]);
  const [instr, setInstr] = useState('');
  const [sub, setSub] = useState(true);
  const [qty, setQty] = useState(1);
  const [err, setErr] = useState('');
  const results = useMemo(() => (drug || manual ? [] : store.searchDrugs(q)), [q, drug, manual, store]);

  const pick = (d: Drug) => {
    setDrug(d);
    setDose(d.form === 'شراب' ? '5 مل' : d.form === 'كبسول' ? 'كبسولة' : d.form === 'بخاخ' ? 'بخة' : 'قرص');
  };

  const submit = () => {
    if (!drug && !manual) return setErr('اختر دواء من القائمة أو اكتبه يدوياً');
    if (manual && !mName.trim()) return setErr('اكتب اسم الدواء');
    if (drug?.controlled) return setErr('الأدوية المخدرة والمؤثرات العقلية لا تُكتب إلكترونياً في هذه المرحلة');
    onAdd({
      drugId: manual ? undefined : drug!.id,
      name: manual ? mName.trim() : `${drug!.trade} ${drug!.strength}`,
      ingredient: manual ? mIng.trim() : drug!.ingredient,
      strength: manual ? mStr.trim() : drug!.strength,
      form: manual ? '' : drug!.form,
      dose: dose.trim() || 'حسب الإرشادات', frequency: freq, duration: dur, instructions: instr.trim(),
      substitution: sub, manual, qty, dispensed: 0,
    });
  };

  return (
    <Modal title="إضافة دواء" onClose={onClose}>
      {!drug && !manual && (
        <>
          <input autoFocus dir="ltr" placeholder="اكتب أول حروف الاسم التجاري أو المادة الفعالة" value={q} onChange={(e) => setQ(e.target.value)} />
          <div className="card flat">
            {results.map((d) => (
              <button className="item" key={d.id} onClick={() => pick(d)}>
                <span style={{ flex: 1 }}>
                  <b className="ltr">{d.trade} {d.strength}</b>
                  <div className="small mute ltr">{d.ingredient} · {d.form}</div>
                </span>
                {d.controlled && <Chip tone="bad">مخدر/مؤثر عقلي</Chip>}
              </button>
            ))}
            {q && !results.length && <p className="mute" style={{ padding: 12, margin: 0 }}>مش موجود في قاعدة الأدوية.</p>}
          </div>
          <button className="btn" onClick={() => setManual(true)}>✎ اكتب الدواء يدوياً</button>
        </>
      )}
      {drug && (
        <div className="spread card">
          <div><b className="ltr">{drug.trade} {drug.strength}</b><div className="small mute ltr">{drug.ingredient} · {drug.form}</div></div>
          <button className="btn sm" onClick={() => setDrug(null)}>تغيير</button>
        </div>
      )}
      {manual && (
        <>
          <div className="alert warn">هيظهر للصيدلية إنه مكتوب يدوياً وغير موثق في قاعدة الأدوية.</div>
          <label className="f">اسم الدواء<input value={mName} onChange={(e) => setMName(e.target.value)} /></label>
          <div className="grid g3">
            <label className="f">المادة الفعالة<input value={mIng} onChange={(e) => setMIng(e.target.value)} /></label>
            <label className="f">التركيز<input value={mStr} onChange={(e) => setMStr(e.target.value)} /></label>
          </div>
        </>
      )}
      {(drug || manual) && (
        <>
          <div className="grid g3">
            <label className="f">الجرعة<input value={dose} onChange={(e) => setDose(e.target.value)} /></label>
            <label className="f">عدد المرات<select value={freq} onChange={(e) => setFreq(e.target.value)}>{FREQUENCIES.map((f) => <option key={f}>{f}</option>)}</select></label>
            <label className="f">المدة<select value={dur} onChange={(e) => setDur(e.target.value)}>{DURATIONS.map((d) => <option key={d}>{d}</option>)}</select></label>
          </div>
          <label className="f">تعليمات<input placeholder="مثلاً: بعد الأكل" value={instr} onChange={(e) => setInstr(e.target.value)} /></label>
          <div className="spread">
            <label className="check"><input type="checkbox" checked={sub} onChange={(e) => setSub(e.target.checked)} />مسموح بالبديل (نفس المادة والتركيز)</label>
            <label className="row">الكمية (علب)<input type="number" min={1} max={12} value={qty} onChange={(e) => setQty(Math.max(1, Math.min(12, Number(e.target.value) || 1)))} style={{ width: 80 }} /></label>
          </div>
          <button className="btn primary" onClick={submit}>إضافة للروشتة</button>
        </>
      )}
      {err && <div className="alert bad">{err}</div>}
    </Modal>
  );
}

// --------------------------------------------------------------- patients

function Patients() {
  const store = useStore();
  const doctorId = useDoctorId();
  const [code, setCode] = useState('');
  const [found, setFound] = useState<Patient | null>(null);
  const [open, setOpen] = useState<string | null>(null);
  const mine = store.state.patients.filter((p) => store.doctorMayOpen(doctorId, p.id));

  if (open) return <Visit patientId={open} onDone={() => setOpen(null)} />;

  const search = () => {
    const p = store.findPatientByCode(code);
    setFound(p ?? null);
    if (!p) toast('لا يوجد مريض بهذا الرقم الطبي', true);
  };

  return (
    <>
      <h1>المرضى</h1>
      <div className="card stack">
        <h3>البحث برقم المريض الطبي</h3>
        <div className="row">
          <input dir="ltr" placeholder="EG-XXXX-XXXX" value={code} onChange={(e) => setCode(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && search()} style={{ maxWidth: 280 }} />
          <button className="btn primary" onClick={search}>بحث</button>
        </div>
        <p className="small mute" style={{ margin: 0 }}>للتجربة: الرقم الطبي لـ {store.patient('pat-5').name} هو <span className="code">{store.patient('pat-5').code}</span></p>
        {found && (
          <div className="card spread">
            <div><b>{found.name}</b> <span className="mute">· {store.age(found)} سنة</span></div>
            {store.doctorMayOpen(doctorId, found.id) ? (
              <button className="btn primary" onClick={() => setOpen(found.id)}>فتح الملف</button>
            ) : (
              <div className="row">
                <span className="small mute">لا يمكن فتح الملف بدون موافقة المريض</span>
                <button className="btn" onClick={() => {
                  store.grantConsentDemo(doctorId, found.id);
                  toast('محاكاة: المريض وافق من تطبيقه لمدة 30 يوماً');
                }}>طلب موافقة المريض</button>
              </div>
            )}
          </div>
        )}
      </div>
      <div className="card flat">
        <h2 style={{ padding: '14px 16px' }}>مرضاي ({mine.length})</h2>
        <div className="scroll">
          <table>
            <thead><tr><th>الاسم</th><th>السن</th><th>أمراض مزمنة</th><th>آخر زيارة</th></tr></thead>
            <tbody>
              {mine.map((p) => {
                const last = store.state.encounters.filter((e) => e.patientId === p.id && e.doctorId === doctorId).sort((a, b) => b.at - a.at)[0];
                return (
                  <tr key={p.id} className="click" onClick={() => setOpen(p.id)}>
                    <td><b>{p.name}</b></td>
                    <td>{store.age(p)}</td>
                    <td>{p.chronic.join('، ') || '—'}</td>
                    <td>{last ? fmtDate(last.at) : 'لم يُكشف بعد'}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>
    </>
  );
}

// ----------------------------------------------------------- prescriptions

function Prescriptions() {
  const store = useStore();
  const doctorId = useDoctorId();
  const list = store.state.prescriptions.filter((r) => r.doctorId === doctorId).sort((a, b) => b.issuedAt - a.issuedAt);
  return (
    <>
      <h1>الروشتات</h1>
      {!list.length && <Empty>لم تكتب روشتات بعد.</Empty>}
      <div className="card flat scroll">
        <table>
          <thead><tr><th>الرقم</th><th>المريض</th><th>الأدوية</th><th>التاريخ</th><th>الحالة</th><th></th></tr></thead>
          <tbody>
            {list.map((rx) => (
              <tr key={rx.id}>
                <td className="code">{rx.code}</td>
                <td>{store.patient(rx.patientId).name}</td>
                <td className="ltr">{rx.items.map((i) => i.dispensedAs ? `${i.name} → ${i.dispensedAs}` : i.name).join('، ')}</td>
                <td>{fmtDayTime(rx.issuedAt)}</td>
                <td><RxChip s={rx.status} /></td>
                <td>{rx.status === 'fresh' && <button className="btn sm danger" onClick={() => guarded(() => store.cancelPrescription(rx.id, doctorId), 'تم إلغاء الروشتة')}>إلغاء</button>}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function MyOrders() {
  const store = useStore();
  const doctorId = useDoctorId();
  const list = store.state.orders.filter((o) => o.doctorId === doctorId).sort((a, b) => b.createdAt - a.createdAt);
  const [open, setOpen] = useState<Order | null>(null);
  return (
    <>
      <h1>التحاليل والأشعة المطلوبة</h1>
      <div className="card flat scroll">
        <table>
          <thead><tr><th>المريض</th><th>المطلوب</th><th>المكان</th><th>التاريخ</th><th>الحالة</th></tr></thead>
          <tbody>
            {list.map((o) => (
              <tr key={o.id} className="click" onClick={() => setOpen(o)}>
                <td>{store.patient(o.patientId).name}</td>
                <td>{o.tests.join('، ')}</td>
                <td>{store.facility(o.facilityId).name}</td>
                <td>{fmtDay(o.createdAt)}</td>
                <td><OrderChip s={o.status} /></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {open && (
        <Modal title={`${store.patient(open.patientId).name} · ${open.code}`} onClose={() => setOpen(null)}>
          {open.status === 'ready' ? <ResultView o={open} /> : <p className="mute">النتيجة لم تصدر بعد ({`حالة الطلب: `}<OrderChip s={open.status} />).</p>}
        </Modal>
      )}
    </>
  );
}

// ---------------------------------------------------------------- reports

function Reports() {
  const store = useStore();
  const doctorId = useDoctorId();
  const s = store.state;
  const enc = s.encounters.filter((e) => e.doctorId === doctorId);
  const rxs = s.prescriptions.filter((r) => r.doctorId === doctorId);
  const patients = new Set(enc.map((e) => e.patientId));
  const count = (xs: string[]) => Object.entries(xs.reduce<Record<string, number>>((m, x) => ((m[x] = (m[x] ?? 0) + 1), m), {}))
    .map(([label, value]) => ({ label, value }))
    .sort((a, b) => b.value - a.value)
    .slice(0, 6);
  const dispensed = rxs.filter((r) => r.status === 'dispensed' || r.status === 'partial').length;
  const byStatus = (Object.keys(RX_STATUS) as (keyof typeof RX_STATUS)[]).map((k) => ({ label: RX_STATUS[k], value: rxs.filter((r) => r.status === k).length })).filter((r) => r.value);
  return (
    <>
      <h1>التقارير</h1>
      <div className="kpis">
        <Kpi value={patients.size} label="عدد المرضى" />
        <Kpi value={enc.length} label="عدد الزيارات" />
        <Kpi value={rxs.length} label="روشتات صادرة" />
        <Kpi value={rxs.length ? `${Math.round((dispensed / rxs.length) * 100)}%` : '—'} label="نسبة صرف الروشتات" />
      </div>
      <div className="grid g2">
        <div className="card stack"><h3>أكثر التشخيصات</h3><Bars rows={count(enc.map((e) => e.diagnosis))} /></div>
        <div className="card stack"><h3>أكثر الأدوية وصفاً</h3><Bars rows={count(rxs.flatMap((r) => r.items.map((i) => i.name)))} /></div>
        <div className="card stack"><h3>حالة الروشتات</h3><Bars rows={byStatus} /></div>
      </div>
      <p className="small mute">التقارير لا تعرض بيانات شخصية لمرضى خارج صلاحيتك.</p>
    </>
  );
}
