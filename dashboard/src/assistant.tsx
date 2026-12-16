import { useState } from 'react';
import type { Page } from './App';
import { ClinicWalkIn, Schedule } from './doctor';
import type { ApptStatus } from './types';
import { Chip, Empty, Kpi, Modal, fmtDay, fmtDayTime, fmtTime, guarded, toast, useStore } from './ui';

/**
 * The clinic assistant (receptionist): same clinic, same schedule, same queue as the
 * doctor, but no medical content: no diagnoses, prescriptions, results or allergies.
 */
export function assistantPages(): Page[] {
  return [
    { id: 'reception', label: 'استقبال اليوم', icon: 'calendar', render: () => <Reception /> },
    { id: 'book', label: 'حجز لمريض', icon: 'phone', render: () => <BookForPatient /> },
    { id: 'schedule', label: 'مواعيد العيادة', icon: 'clock', render: () => <Schedule /> },
  ];
}

const LABEL: Record<ApptStatus, string> = { booked: 'محجوز', arrived: 'في الانتظار', done: 'تم الكشف', cancelled: 'ملغي', no_show: 'لم يحضر' };
const TONE: Record<ApptStatus, 'info' | 'warn' | 'good' | 'bad'> = { booked: 'info', arrived: 'warn', done: 'good', cancelled: 'bad', no_show: 'bad' };

const maskPhone = (p: string) => (p.length > 6 ? `${p.slice(0, 6)}****${p.slice(-3)}` : p);

function Reception() {
  const store = useStore();
  const doctorId = store.current!.doctorId!;
  const d = store.doctor(doctorId);
  const today = store.appointmentsOn(doctorId, Date.now());
  const next = store.nextInQueue(doctorId);
  const [walkIn, setWalkIn] = useState(false);
  const [cancel, setCancel] = useState<string | null>(null);
  const waiting = today.filter((a) => a.status === 'arrived');
  return (
    <>
      <h1>استقبال عيادة {d.name}</h1>
      <p className="mute" style={{ margin: 0 }}>بتشوف المواعيد والانتظار بس. التشخيص والروشتات والنتائج للطبيب وحده.</p>
      <div className="row">
        <button className="btn primary" disabled={!next} onClick={() => {
          if (!next) return;
          if (next.status === 'booked') store.setAppointmentStatus(next.id, 'arrived');
          toast(`اتبعت إشعار لـ ${store.patient(next.patientId).name}: اتفضل على الدكتور`);
        }}>📣 نادي اللي بعده{next ? `: ${store.patient(next.patientId).name}` : ''}</button>
        <button className="btn" onClick={() => setWalkIn(true)}>+ مريض بدون حجز</button>
      </div>
      {walkIn && <ClinicWalkIn action="ضيفه لقائمة الانتظار" onClose={() => setWalkIn(false)} onOpen={(pid) => { setWalkIn(false); toast(`${store.patient(pid).name} اتضاف للانتظار`); }} />}
      <div className="kpis">
        <Kpi value={today.length} label="مواعيد اليوم" />
        <Kpi value={waiting.length} label="في الانتظار" />
        <Kpi value={today.filter((a) => a.status === 'done').length} label="تم الكشف" />
        <Kpi value={store.freeSlots(doctorId, Date.now()).length} label="مواعيد فاضية النهارده" />
      </div>
      <div className="card flat">
        <h2 style={{ padding: '14px 16px' }}>قائمة اليوم ({fmtDay(Date.now())})</h2>
        {!today.length && <Empty>لا توجد مواعيد اليوم.</Empty>}
        {today.map((a) => {
          const p = store.patient(a.patientId);
          return (
            <div className="item" key={a.id} style={{ cursor: 'default' }}>
              <span className="time">{fmtTime(a.start)}</span>
              <span style={{ flex: 1 }}><b>{p.name}</b> <span className="mute small ltr">· {maskPhone(p.phone)}</span></span>
              <Chip tone={TONE[a.status]}>{LABEL[a.status]}</Chip>
              {a.status === 'booked' && (
                <>
                  <button className="btn sm" onClick={() => store.setAppointmentStatus(a.id, 'arrived')}>وصل</button>
                  <button className="btn sm danger" onClick={() => setCancel(a.id)}>إلغاء</button>
                </>
              )}
            </div>
          );
        })}
      </div>
      {cancel && (
        <Modal title="إلغاء الحجز" onClose={() => setCancel(null)}>
          <p style={{ margin: 0 }}>إلغاء حجز {store.patient(store.state.appointments.find((a) => a.id === cancel)!.patientId).name}؟ هيوصله إشعار إن الموعد اتلغى.</p>
          <div className="row">
            <button className="btn danger" onClick={() => { store.setAppointmentStatus(cancel, 'cancelled'); setCancel(null); toast('اتلغى الحجز واتبعت إشعار للمريض'); }}>إلغاء الحجز</button>
            <button className="btn" onClick={() => setCancel(null)}>رجوع</button>
          </div>
        </Modal>
      )}
    </>
  );
}

/** A patient calls the clinic: find them (or open a record), pick a free slot. */
function BookForPatient() {
  const store = useStore();
  const doctorId = store.current!.doctorId!;
  const [pid, setPid] = useState<string | null>(null);
  const [finding, setFinding] = useState(false);
  const now = new Date();
  const days = Array.from({ length: 10 }, (_, i) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + i).getTime());
  const [day, setDay] = useState(days.find((x) => store.freeSlots(doctorId, x).length) ?? days[0]);
  const p = pid ? store.patient(pid) : undefined;
  const slots = store.slotsView(doctorId, day);
  return (
    <>
      <h1>حجز لمريض بالتليفون</h1>
      <div className="card stack">
        {p ? (
          <div className="spread"><span>المريض: <b>{p.name}</b> <span className="ltr small mute">{maskPhone(p.phone)}</span></span><button className="btn sm" onClick={() => setPid(null)}>مريض تاني</button></div>
        ) : (
          <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => setFinding(true)}>دوّر على المريض أو سجّله</button>
        )}
      </div>
      {finding && <ClinicWalkInPicker onClose={() => setFinding(false)} onPick={(id) => { setPid(id); setFinding(false); }} />}
      <div className="row">
        {days.map((x) => {
          const n = store.freeSlots(doctorId, x).length;
          return (
            <button key={x} className={`btn sm ${x === day ? 'primary' : ''}`} onClick={() => setDay(x)} disabled={!store.isWorkingDay(doctorId, x)}>
              {fmtDay(x)} · {store.isWorkingDay(doctorId, x) ? `${n} فاضي` : 'إجازة'}
            </button>
          );
        })}
      </div>
      <div className="card stack">
        <h3>مواعيد {fmtDay(day)}</h3>
        {!slots.length && <Empty>لا توجد مواعيد في اليوم ده.</Empty>}
        <div className="slots">
          {slots.map((s) => (
            <button key={s.at} type="button" className={`slot ${s.free ? '' : 'taken'}`} disabled={!s.free || !p} style={{ cursor: s.free && p ? 'pointer' : 'default' }}
              onClick={() => guarded(() => store.bookForPatient(p!.id, s.at), `اتحجز ${p!.name} ${fmtDayTime(s.at)} وهيوصله تأكيد`)}>
              {fmtTime(s.at)}
            </button>
          ))}
        </div>
        {!p && <p className="small mute" style={{ margin: 0 }}>اختار المريض الأول، وبعدين اضغط على الموعد.</p>}
      </div>
    </>
  );
}

/** Same search-or-register form as the walk-in, but it only picks the patient. */
function ClinicWalkInPicker({ onClose, onPick }: { onClose: () => void; onPick: (patientId: string) => void }) {
  const store = useStore();
  const [q, setQ] = useState('');
  const [searched, setSearched] = useState(false);
  const [name, setName] = useState('');
  const [birth, setBirth] = useState('');
  const [gender, setGender] = useState<'male' | 'female'>('male');
  const found = searched ? store.findForDesk(q) : undefined;
  return (
    <Modal title="المريض" onClose={onClose}>
      <form className="row" onSubmit={(e) => { e.preventDefault(); setSearched(true); }}>
        <input dir="ltr" style={{ flex: 1 }} value={q} onChange={(e) => { setQ(e.target.value); setSearched(false); }} placeholder="رقم الموبايل أو الرقم الطبي" aria-label="رقم الموبايل أو الرقم الطبي" />
        <button className="btn">بحث</button>
      </form>
      {found && <button className="btn primary" onClick={() => onPick(found.id)}>اختار {found.name}</button>}
      {searched && !found && (
        <div className="card flat stack">
          <b>مش مسجل. افتح له ملف:</b>
          <input value={name} onChange={(e) => setName(e.target.value)} placeholder="الاسم بالكامل" aria-label="الاسم" />
          <div className="row">
            <label className="small">تاريخ الميلاد <input type="date" value={birth} onChange={(e) => setBirth(e.target.value)} /></label>
            <select value={gender} onChange={(e) => setGender(e.target.value as 'male' | 'female')} aria-label="النوع" style={{ width: 'auto' }}>
              <option value="male">ذكر</option><option value="female">أنثى</option>
            </select>
          </div>
          <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => { let id = ''; if (guarded(() => { id = store.registerWalkIn({ phone: q, name, birth, gender }).id; }, 'اتفتح الملف واتبعتت رسالة للمريض')) onPick(id); }}>افتح الملف واختاره</button>
        </div>
      )}
    </Modal>
  );
}

/** The doctor's page to add or stop assistants. */
export function Team() {
  const store = useStore();
  const doctorId = store.current!.doctorId!;
  const list = store.assistantsOf(doctorId);
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  return (
    <>
      <h1>فريق العيادة</h1>
      <div className="alert info small">
        المساعد بيدخل بحسابه ورقم موبايله، ويشتغل على نفس مواعيد ونفس قائمة انتظار عيادتك: يحجز بالتليفون، ويسجّل الوصول، وينادي الدور، ويقفل أو يفتح المواعيد.
        مش بيشوف التشخيص ولا الروشتات ولا النتائج ولا الحساسية، وكل حاجة بيعملها بتتسجل باسمه.
      </div>
      {!list.length && <Empty>مفيش مساعدين لسه.</Empty>}
      {list.map((a) => (
        <div key={a.id} className="card flat spread">
          <span><b>{a.name}</b> <span className="ltr small mute">{maskPhone(a.phone)}</span></span>
          <button className="btn sm danger" onClick={() => guarded(() => store.removeAssistant(a.id), 'اتوقف حساب المساعد')}>إيقاف</button>
        </div>
      ))}
      <div className="card stack">
        <h3>إضافة مساعد</h3>
        <div className="row">
          <input value={name} onChange={(e) => setName(e.target.value)} placeholder="الاسم بالكامل" aria-label="اسم المساعد" style={{ flex: 2, minWidth: 180 }} />
          <input dir="ltr" value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="01xxxxxxxxx" aria-label="موبايل المساعد" style={{ flex: 1, minWidth: 150 }} />
        </div>
        <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => { if (guarded(() => store.addAssistant(doctorId, name, phone), 'اتضاف المساعد ووصلته رسالة بالدخول')) { setName(''); setPhone(''); } }}>إضافة</button>
      </div>
    </>
  );
}
