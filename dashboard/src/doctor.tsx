import { ProviderAds } from './ads';
import { Inbox } from './messages';
import { Team } from './assistant';
import { useMemo, useState } from 'react';
import { DURATIONS, FREQUENCIES, LAB_TESTS, RADIOLOGY_TESTS } from './seed';
import type { Drug, Order, Patient, Prescription, RxItem } from './types';
import { RX_STATUS } from './types';
import type { Page } from './App';
import { Bars, Chip, Empty, Gallery, Info, Kpi, Modal, OrderChip, RxChip, fmtDate, fmtDay, fmtDayTime, fmtTime, guarded, money, toast, useStore } from './ui';

const APPT_LABEL = { booked: 'محجوز', arrived: 'وصل العيادة', done: 'تم الكشف', cancelled: 'ملغي', no_show: 'لم يحضر' } as const;
const APPT_TONE = { booked: 'info', arrived: 'warn', done: 'good', cancelled: 'bad', no_show: 'neutral' } as const;

export function doctorPages(): Page[] {
  return [
    { id: 'today', label: 'مواعيد اليوم', icon: 'calendar', render: () => <Today /> },
    { id: 'patients', label: 'المرضى', icon: 'users', render: () => <Patients /> },
    { id: 'messages', label: 'الرسائل', icon: 'msg', render: () => <DoctorInbox />, badge: (s) => s.unanswered({ doctorId: s.current?.doctorId }) },
    { id: 'schedule', label: 'مواعيد العيادة', icon: 'clock', render: () => <Schedule /> },
    { id: 'rx', label: 'الروشتات', icon: 'rx', render: () => <Prescriptions /> },
    { id: 'orders', label: 'التحاليل والأشعة', icon: 'flask', render: () => <MyOrders /> },
    { id: 'reports', label: 'التقارير', icon: 'chart', render: () => <Reports /> },
    { id: 'team', label: 'فريق العيادة', icon: 'users', render: () => <Team /> },
    { id: 'ads', label: 'الإعلانات', icon: 'msg', render: () => <ProviderAds /> },
  ];
}

function useDoctorId() {
  return useStore().current!.doctorId!;
}

// ------------------------------------------------------------------ today

function DoctorInbox() {
  return <Inbox doctorId={useDoctorId()} />;
}

/** A patient at the clinic without a booking: found by phone or Patient ID, or registered. */
export function ClinicWalkIn({ onClose, onOpen, action = 'ضيفه للانتظار وابدأ الكشف' }: { onClose: () => void; onOpen: (patientId: string, apptId: string) => void; action?: string }) {
  const store = useStore();
  const doctorId = useDoctorId();
  const [q, setQ] = useState('');
  const [searched, setSearched] = useState(false);
  const [pid, setPid] = useState<string | null>(null);
  const [name, setName] = useState('');
  const [birth, setBirth] = useState('');
  const [gender, setGender] = useState<'male' | 'female'>('male');
  const p = pid ? store.patient(pid) : undefined;
  return (
    <Modal title="مريض في العيادة بدون حجز" onClose={onClose}>
      <form className="row" onSubmit={(e) => { e.preventDefault(); setPid(store.findForDesk(q)?.id ?? null); setSearched(true); }}>
        <input dir="ltr" style={{ flex: 1 }} value={q} onChange={(e) => setQ(e.target.value)} placeholder="رقم الموبايل أو الرقم الطبي" aria-label="رقم الموبايل أو الرقم الطبي" />
        <button className="btn">بحث</button>
      </form>
      {p && <div className="alert good"><b>{p.name}</b> · {store.age(p)} سنة · {store.hasApp(p) ? 'على التطبيق' : 'له ملف ولسه ما دخلش التطبيق'}</div>}
      {searched && !p && (
        <div className="card flat stack">
          <b>مش مسجل. افتح له ملف:</b>
          <input value={name} onChange={(e) => setName(e.target.value)} placeholder="الاسم بالكامل" aria-label="الاسم" />
          <div className="row">
            <label className="small">تاريخ الميلاد <input type="date" value={birth} onChange={(e) => setBirth(e.target.value)} /></label>
            <select value={gender} onChange={(e) => setGender(e.target.value as 'male' | 'female')} aria-label="النوع" style={{ width: 'auto' }}>
              <option value="male">ذكر</option><option value="female">أنثى</option>
            </select>
          </div>
          <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => guarded(() => setPid(store.registerWalkIn({ phone: q, name, birth, gender }).id), 'اتفتح الملف واتبعتت رسالة للمريض')}>افتح الملف</button>
        </div>
      )}
      {p && (
        <button className="btn primary" onClick={() => { const a = store.clinicWalkIn(doctorId, p.id); onOpen(p.id, a.id); }}>{action}</button>
      )}
    </Modal>
  );
}

function Today() {
  const store = useStore();
  const doctorId = useDoctorId();
  const d = store.doctor(doctorId);
  const [visit, setVisit] = useState<{ patientId: string; apptId?: string } | null>(null);
  const [walkIn, setWalkIn] = useState(false);
  const today = store.appointmentsOn(doctorId, Date.now());
  const alerts = store.alertsFor(doctorId);
  const next = store.nextInQueue(doctorId);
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
      {alerts.map((a) => (
        <div key={a.id} className="alert bad spread">
          <span>⚠ نتيجة حرجة من المعمل: <b>{store.patient(a.patientId).name}</b> · {a.text}</span>
          <span className="row">
            <button className="btn sm" onClick={() => { store.seeAlert(a.id); setVisit({ patientId: a.patientId }); }}>افتح الملف</button>
            <button className="btn sm" onClick={() => store.seeAlert(a.id)}>تم الاطلاع</button>
          </span>
        </div>
      ))}
      <div className="row">
        <button className="btn primary" disabled={!next} onClick={() => {
          if (!next) return;
          toast(`وصل إشعار لـ ${store.patient(next.patientId).name} إن دوره جه`);
          setVisit({ patientId: next.patientId, apptId: next.id });
        }}>📣 نادي اللي بعده{next ? `: ${store.patient(next.patientId).name}` : ''}</button>
        <button className="btn" onClick={() => setWalkIn(true)}>+ مريض بدون حجز</button>
      </div>
      {walkIn && <ClinicWalkIn onClose={() => setWalkIn(false)} onOpen={(patientId, apptId) => { setWalkIn(false); setVisit({ patientId, apptId }); }} />}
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
  const [vitals, setVitals] = useState({ bp: '', pulse: '', temp: '', weight: '' });
  const [followUp, setFollowUp] = useState(0);
  const [tplName, setTplName] = useState('');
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
      const e = store.finishVisit({
        doctorId, patientId, appointmentId: apptId, complaint, diagnosis, notes, items, rxNotes, labTests: labs, labId, radTests: rads, radId,
        vitals: Object.values(vitals).some(Boolean) ? vitals : undefined, followUpAfterDays: followUp || undefined,
      });
      rxCode = e.rxId ? store.rx(e.rxId)!.code : '';
      if (e.followUp) rxCode += ` · متابعة ${fmtDayTime(e.followUp)}`;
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
            <div className="grid g2" style={{ gap: 8 }}>
              <label className="f">الضغط<input dir="ltr" placeholder="120/80" value={vitals.bp} onChange={(e) => setVitals({ ...vitals, bp: e.target.value })} /></label>
              <label className="f">النبض<input dir="ltr" placeholder="78" value={vitals.pulse} onChange={(e) => setVitals({ ...vitals, pulse: e.target.value })} /></label>
              <label className="f">الحرارة<input dir="ltr" placeholder="37.2" value={vitals.temp} onChange={(e) => setVitals({ ...vitals, temp: e.target.value })} /></label>
              <label className="f">الوزن (كجم)<input dir="ltr" placeholder="82" value={vitals.weight} onChange={(e) => setVitals({ ...vitals, weight: e.target.value })} /></label>
            </div>
          </div>
          <div className="card stack">
            <div className="spread">
              <h3>الروشتة</h3>
              <button className="btn primary sm" onClick={() => setAdding(true)}>+ إضافة دواء</button>
            </div>
            {store.templatesOf(doctorId).length > 0 && (
              <div className="row">
                <span className="small mute">قوالب جاهزة:</span>
                {store.templatesOf(doctorId).map((t) => (
                  <button key={t.id} className="btn sm" onClick={() => {
                    const clashes = t.items.filter((i) => store.allergyClash(p, i));
                    setItems((x) => [...x, ...t.items.filter((i) => !store.allergyClash(p, i)).map((i) => ({ ...i }))]);
                    if (clashes.length) toast(`ما اتضافش ${clashes.map((i) => i.name).join('، ')} بسبب حساسية المريض`, true);
                  }}>{t.name}</button>
                ))}
              </div>
            )}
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
            {items.length > 0 && (
              <div className="row">
                <input placeholder="احفظها كقالب: اسم القالب" value={tplName} onChange={(e) => setTplName(e.target.value)} aria-label="اسم القالب" style={{ flex: 1, minWidth: 180 }} />
                <button className="btn sm" onClick={() => { if (guarded(() => store.saveTemplate(doctorId, tplName, items), 'اتحفظ القالب')) setTplName(''); }}>حفظ كقالب</button>
              </div>
            )}
          </div>
          <div className="card stack">
            <h3>طلب تحاليل</h3>
            <div className="row">{LAB_TESTS.map((t) => <label key={t} className="check"><input type="checkbox" checked={labs.includes(t)} onChange={() => toggle(labs, setLabs, t)} />{t}</label>)}</div>
            {labs.length > 0 && <label className="f">المعمل<select value={labId} onChange={(e) => setLabId(e.target.value)}>{labsList.map((f) => <option key={f.id} value={f.id}>{f.name} – {f.city}</option>)}</select></label>}
            <h3>طلب أشعة</h3>
            <div className="row">{RADIOLOGY_TESTS.map((t) => <label key={t} className="check"><input type="checkbox" checked={rads.includes(t)} onChange={() => toggle(rads, setRads, t)} />{t}</label>)}</div>
            {rads.length > 0 && <label className="f">مركز الأشعة<select value={radId} onChange={(e) => setRadId(e.target.value)}>{radsList.map((f) => <option key={f.id} value={f.id}>{f.name} – {f.city}</option>)}</select></label>}
          </div>
          <label className="f">ميعاد المتابعة
            <select value={followUp} onChange={(e) => setFollowUp(Number(e.target.value))}>
              <option value={0}>بدون</option><option value={7}>بعد أسبوع</option><option value={14}>بعد أسبوعين</option><option value={30}>بعد شهر</option><option value={90}>بعد 3 شهور</option>
            </select>
          </label>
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
                  <td>
                    <b className="ltr">{r.value} {r.unit}</b> {r.flag === 'high' && <Chip tone="bad">مرتفع</Chip>}{r.flag === 'low' && <Chip tone="warn">منخفض</Chip>}
                    {(() => {
                      const prev = store.history(o.patientId, r.test, o.id).filter((h) => h.at < (o.resultAt ?? Infinity))[0];
                      if (!prev) return null;
                      const a = parseFloat(r.value), b = parseFloat(prev.value);
                      const arrow = isNaN(a) || isNaN(b) || a === b ? '' : a > b ? ' ↑' : ' ↓';
                      return <div className="small mute">السابق: <span className="ltr">{prev.value} {prev.unit}</span> ({fmtDate(prev.at)}){arrow}</div>;
                    })()}
                  </td>
                  <td className="ltr mute">{r.range}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {o.report && <p style={{ margin: 0, whiteSpace: 'pre-wrap' }}>{o.report}</p>}
      <Gallery images={o.images} label={o.type === 'lab' ? 'التقرير الأصلي' : 'صورة الأشعة'} />
      {o.aiAssisted && <span className="small mute">القيم استُخرجت بالذكاء الاصطناعي وراجعها {o.reviewedBy}.</span>}
    </div>
  );
}

export function Timeline({ patientId }: { patientId: string }) {
  const store = useStore();
  const [open, setOpen] = useState<{ kind: 'visit' | 'rx' | 'lab' | 'radiology'; ref: string; title: string } | null>(null);
  const items = store.timeline(patientId);
  if (!items.length) return <p className="mute">لا يوجد سجل بعد.</p>;
  const kind = { visit: 'زيارة', rx: 'روشتة', lab: 'تحاليل', radiology: 'أشعة' } as const;
  return (
    <>
      <p className="small mute" style={{ margin: 0 }}>اضغط على أي سطر لعرض تفاصيله وصوره.</p>
      <div className="tl">
        {items.map((e) => (
          <div className="e" key={e.kind + e.ref}>
            <button className="tl-btn" onClick={() => setOpen(e)}>
              <div><Chip tone="info">{kind[e.kind]}</Chip> <b>{e.title}</b></div>
              <div className="small">{e.detail}</div>
              <div className="small mute">{fmtDate(e.at)}</div>
            </button>
          </div>
        ))}
      </div>
      {open && (
        <Modal title={`${kind[open.kind]}: ${open.title}`} onClose={() => setOpen(null)}>
          <RecordDetail kind={open.kind} refId={open.ref} />
        </Modal>
      )}
    </>
  );
}

/** One entry of the medical record, in full: visit, prescription, lab or radiology. */
function RecordDetail({ kind, refId }: { kind: 'visit' | 'rx' | 'lab' | 'radiology'; refId: string }) {
  const store = useStore();
  if (kind === 'rx') return <RxDetail rx={store.rx(refId)!} />;
  if (kind === 'lab' || kind === 'radiology') {
    const o = store.order(refId)!;
    return o.status === 'ready' ? <ResultView o={o} /> : <p>النتيجة لم تصدر بعد. الحالة: <OrderChip s={o.status} /></p>;
  }
  const e = store.state.encounters.find((x) => x.id === refId)!;
  const rx = e.rxId ? store.rx(e.rxId) : undefined;
  return (
    <div className="stack">
      <div className="stack" style={{ gap: 4 }}>
        <Info label="التاريخ">{fmtDayTime(e.at)}</Info>
        <Info label="الطبيب">{store.doctor(e.doctorId).name} · {store.doctor(e.doctorId).specialty}</Info>
        <Info label="الشكوى">{e.complaint || '—'}</Info>
        <Info label="التشخيص"><b>{e.diagnosis}</b></Info>
        {e.notes && <Info label="ملاحظات">{e.notes}</Info>}
        {e.vitals && (
          <Info label="العلامات الحيوية">
            <span className="ltr">{[e.vitals.bp && `BP ${e.vitals.bp}`, e.vitals.pulse && `Pulse ${e.vitals.pulse}`, e.vitals.temp && `T ${e.vitals.temp}°`, e.vitals.weight && `${e.vitals.weight} kg`].filter(Boolean).join(' · ')}</span>
          </Info>
        )}
        {e.followUp && <Info label="المتابعة">{fmtDayTime(e.followUp)}</Info>}
      </div>
      {rx && <><h3>الروشتة</h3><RxDetail rx={rx} /></>}
      {e.orderIds.map((id) => {
        const o = store.order(id)!;
        return (
          <div key={id} className="card stack">
            {o.status === 'ready' ? <ResultView o={o} /> : <div className="spread"><b>{o.tests.join('، ')}</b><OrderChip s={o.status} /></div>}
          </div>
        );
      })}
    </div>
  );
}

function RxDetail({ rx }: { rx: Prescription }) {
  const store = useStore();
  return (
    <div className="stack">
      <div className="spread"><span className="code">{rx.code}</span><RxChip s={rx.status} /></div>
      <div className="scroll">
        <table>
          <thead><tr><th>الدواء</th><th>الجرعة</th><th>صُرف</th></tr></thead>
          <tbody>
            {rx.items.map((i, k) => (
              <tr key={k}>
                <td><b className="ltr">{i.name}</b>{i.manual && <> <Chip tone="warn">يدوي</Chip></>}{!i.substitution && <> <Chip tone="warn">بدون بديل</Chip></>}</td>
                <td className="small">{i.dose} · {i.frequency} · {i.duration}{i.instructions ? ` · ${i.instructions}` : ''}</td>
                <td>{i.dispensed} من {i.qty}{i.dispensedAs && <div className="small mute ltr">صُرف بديل: {i.dispensedAs}</div>}{i.unavailable && i.dispensed < i.qty && <div><Chip tone="bad">لم يتوفر</Chip></div>}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {rx.notes && <Info label="ملاحظات">{rx.notes}</Info>}
      {rx.events.map((ev, k) => <div key={k} className="small"><b>{ev.summary}</b> <span className="mute">· {store.facility(ev.facilityId).name} · {fmtDayTime(ev.at)}</span></div>)}
    </div>
  );
}

// --------------------------------------------------------------- schedule

const WEEK = [6, 0, 1, 2, 3, 4, 5]; // Saturday first, as Egyptian clinics count the week
const DAY_NAME = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];

export function Schedule() {
  const store = useStore();
  const doctorId = useDoctorId();
  const d = store.doctor(doctorId);
  const [start, setStart] = useState(d.startHour);
  const [end, setEnd] = useState(d.endHour);
  const [slot, setSlot] = useState(d.slotMinutes);
  const [fee, setFee] = useState(d.fee);
  const [off, setOff] = useState<number[]>(d.offDays);
  const now = new Date();
  const days = Array.from({ length: 14 }, (_, i) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + i).getTime());
  const [pick, setPick] = useState(days.find((x) => store.isWorkingDay(doctorId, x)) ?? days[0]);
  const [closing, setClosing] = useState<number | null>(null);
  const dirty = start !== d.startHour || end !== d.endHour || slot !== d.slotMinutes || fee !== d.fee || off.join() !== d.offDays.join();

  const save = () => guarded(() => store.updateSchedule(doctorId, { startHour: start, endHour: end, slotMinutes: slot, fee, offDays: off }), 'تم حفظ المواعيد، وظهرت للمرضى في الحجز');
  const hours = Array.from({ length: 25 }, (_, h) => h);
  const hourLabel = (h: number) => (h === 24 ? '12:00 منتصف الليل' : fmtTime(new Date(2000, 0, 1, h).getTime()));

  const allSlots = (day: number) => {
    const base = new Date(day);
    const out: number[] = [];
    for (let m = d.startHour * 60; m + d.slotMinutes <= d.endHour * 60; m += d.slotMinutes) out.push(new Date(base.getFullYear(), base.getMonth(), base.getDate(), 0, m).getTime());
    return out;
  };
  const booked = (day: number) => store.appointmentsOn(doctorId, day).filter((a) => a.status === 'booked' || a.status === 'arrived');
  const free = new Set(store.freeSlots(doctorId, pick));

  const toggle = (day: number) => {
    if (!d.daysOff.includes(day) && booked(day).length) setClosing(day);
    else {
      store.toggleDayOff(doctorId, day);
      toast(d.daysOff.includes(day) ? 'تم إغلاق اليوم' : 'تم فتح اليوم');
    }
  };

  return (
    <>
      <h1>مواعيد العيادة</h1>
      <p className="mute" style={{ margin: 0 }}>اللي تحفظه هنا هو اللي يظهر للمريض وهو بيحجز. الحجوزات الموجودة لا تتغير.</p>
      <div className="grid g2">
        <div className="card stack">
          <h3>أيام العمل</h3>
          <div className="row">
            {WEEK.map((w) => (
              <label key={w} className="check"><input type="checkbox" checked={!off.includes(w)} onChange={(e) => setOff(e.target.checked ? off.filter((x) => x !== w) : [...off, w])} />{DAY_NAME[w]}</label>
            ))}
          </div>
          <div className="grid g3">
            <label className="f">من<select value={start} onChange={(e) => setStart(Number(e.target.value))}>{hours.slice(0, 24).map((h) => <option key={h} value={h}>{hourLabel(h)}</option>)}</select></label>
            <label className="f">إلى<select value={end} onChange={(e) => setEnd(Number(e.target.value))}>{hours.slice(1).map((h) => <option key={h} value={h}>{hourLabel(h)}</option>)}</select></label>
            <label className="f">مدة الكشف<select value={slot} onChange={(e) => setSlot(Number(e.target.value))}>{[10, 15, 20, 30, 45, 60].map((m) => <option key={m} value={m}>{m} دقيقة</option>)}</select></label>
          </div>
          <label className="f">سعر الكشف (يُدفع في العيادة)<input type="number" min={0} step={10} value={fee} onChange={(e) => setFee(Math.max(0, Number(e.target.value) || 0))} style={{ maxWidth: 200 }} /></label>
          <p className="small mute" style={{ margin: 0 }}>
            {end > start ? `${Math.floor(((end - start) * 60) / slot)} موعد في اليوم` : 'ساعة النهاية لازم تكون بعد البداية'} · السعر الحالي {money(d.fee)}
          </p>
          <div className="row">
            <button className="btn primary" disabled={!dirty} onClick={save}>حفظ المواعيد</button>
            {!dirty && <span className="small mute">الزرار بيشتغل لما تغيّر حاجة فوق (الأيام أو الساعات أو المدة أو السعر).</span>}
          </div>
        </div>
        <div className="card stack">
          <div className="spread"><h3>كما يراها المريض: {fmtDay(pick)}</h3><Chip tone="info">{free.size} موعد متاح</Chip></div>
          {!store.isWorkingDay(doctorId, pick) ? <div className="alert warn">العيادة مغلقة في هذا اليوم، ولا يظهر للمريض أي موعد.</div> : (
            <>
              <div className="slots">
                {allSlots(pick).map((t) => {
                  const blocked = store.isBlocked(doctorId, t);
                  const isBooked = booked(pick).some((a) => a.start === t);
                  const past = t <= Date.now();
                  return (
                    <button
                      key={t}
                      type="button"
                      className={`slot ${free.has(t) ? '' : 'taken'}`}
                      disabled={past || isBooked}
                      title={past ? 'فات وقته' : isBooked ? 'محجوز لمريض' : blocked ? 'مقفول: اضغط لفتحه' : 'متاح: اضغط لقفله'}
                      style={blocked ? { background: 'var(--bad-bg, #FCE1DE)', color: '#9B2C20', textDecoration: 'none', cursor: 'pointer' } : { cursor: past || isBooked ? 'default' : 'pointer' }}
                      onClick={() => guarded(() => { const closed = store.toggleSlot(doctorId, t); toast(closed ? `اتقفل موعد ${fmtTime(t)}` : `اتفتح موعد ${fmtTime(t)}`); })}
                    >
                      {blocked ? `🔒 ${fmtTime(t)}` : fmtTime(t)}
                    </button>
                  );
                })}
              </div>
              <div className="row">
                <button className="btn sm" onClick={() => { store.setDayBlocked(doctorId, allSlots(pick), true); toast('اتقفلت كل المواعيد الفاضية في اليوم ده'); }}>اقفل كل الفاضي</button>
                <button className="btn sm" onClick={() => { store.setDayBlocked(doctorId, allSlots(pick), false); toast('اتفتحت المواعيد المقفولة'); }}>افتح المقفول</button>
              </div>
            </>
          )}
          <p className="small mute" style={{ margin: 0 }}>اضغط على أي موعد فاضي علشان تقفله (🔒)، واضغط تاني علشان تفتحه. المشطوب: محجوز أو فات وقته.</p>
        </div>
      </div>
      <div className="card stack">
        <h3>الأيام القادمة</h3>
        <p className="small mute" style={{ margin: 0 }}>اضغط على اليوم لمعاينته. "إغلاق اليوم" لإجازة أو ظرف طارئ.</p>
        <div className="days">
          {days.map((day) => {
            const weeklyOff = d.offDays.includes(new Date(day).getDay());
            const closed = d.daysOff.includes(day);
            const n = booked(day).length;
            return (
              <div key={day} className={`day ${weeklyOff || closed ? 'off' : ''}`} style={{ outline: day === pick ? '2px solid var(--brand)' : undefined }}>
                <button className="tl-btn" onClick={() => setPick(day)}>
                  <b>{fmtDay(day)}</b>
                  <div className="small">{weeklyOff ? 'إجازة أسبوعية' : closed ? 'مغلق' : `${store.freeSlots(doctorId, day).length} متاح · ${n} محجوز`}</div>
                </button>
                {!weeklyOff && <button className="btn sm" style={{ marginTop: 6 }} onClick={() => toggle(day)}>{closed ? 'فتح اليوم' : 'إغلاق اليوم'}</button>}
              </div>
            );
          })}
        </div>
      </div>
      {closing !== null && (
        <Modal title={`إغلاق ${fmtDay(closing)}`} onClose={() => setClosing(null)}>
          <div className="alert warn">فيه {booked(closing).length} مريض حاجز في اليوم ده. لو قفلته هتتلغي حجوزاتهم، ويوصلهم إشعار عشان يحجزوا يوم تاني.</div>
          <ul style={{ margin: 0 }}>{booked(closing).map((a) => <li key={a.id}>{store.patient(a.patientId).name} · {fmtTime(a.start)}</li>)}</ul>
          <div className="row">
            <button className="btn danger" onClick={() => { const n = store.toggleDayOff(doctorId, closing); setClosing(null); toast(`تم إغلاق اليوم وإلغاء ${n} حجز (محاكاة إشعار المرضى)`); }}>إغلاق اليوم وإلغاء الحجوزات</button>
            <button className="btn" onClick={() => setClosing(null)}>رجوع</button>
          </div>
        </Modal>
      )}
    </>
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
  const [shareCode, setShareCode] = useState('');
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
        <div className="row">
          <input dir="ltr" placeholder="كود من تطبيق المريض (6 أرقام)" value={shareCode} onChange={(e) => setShareCode(e.target.value)} style={{ maxWidth: 280 }} aria-label="كود المريض" />
          <button className="btn" onClick={() => {
            let id = '';
            if (guarded(() => { id = store.openByShareCode(doctorId, shareCode).id; }, 'اتفتح الملف ليوم واحد بموافقة المريض')) { setShareCode(''); setOpen(id); }
          }}>فتح بالكود</button>
        </div>
        <p className="small mute" style={{ margin: 0 }}>للتجربة: كود من تطبيق المريض <span className="code">482913</span>. الرقم الطبي لـ {store.patient('pat-5').name} هو <span className="code">{store.patient('pat-5').code}</span></p>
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
