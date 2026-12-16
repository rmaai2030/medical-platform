import { useState } from 'react';
import { understandSearch, type SearchUnderstanding } from './ai';
import type { Page } from './App';
import { RuleError } from './store';
import { Chip, Empty, Info, Modal, Stars, fmtDay, fmtDayTime, fmtTime, guarded, money, toast, useStore } from './ui';

export function patientPages(): Page[] {
  return [
    { id: 'book', label: 'حجز موعد', icon: 'calendar', render: () => <Book /> },
    { id: 'mine', label: 'مواعيدي', icon: 'list', render: () => <Mine /> },
  ];
}

const usePatientId = () => useStore().current!.patientId!;
const DAY = 86_400_000;

function Book() {
  const store = useStore();
  const patientId = usePatientId();
  const [specialty, setSpecialty] = useState<string | null>(null);
  const [city, setCity] = useState<string | null>(null);
  const [sort, setSort] = useState<SearchUnderstanding['sort']>('rating');
  const [doctorId, setDoctorId] = useState<string | null>(null);
  const [q, setQ] = useState('');
  const [busy, setBusy] = useState(false);
  const [got, setGot] = useState<(SearchUnderstanding & { by: 'ai' | 'rules' }) | null>(null);
  const specialties = [...new Set(store.state.doctors.map((d) => d.specialty))];
  const cities = [...new Set(store.state.doctors.map((d) => d.city))];
  if (doctorId) return <DoctorSlots doctorId={doctorId} onBack={() => setDoctorId(null)} />;

  const ask = async (text = q) => {
    if (!text.trim()) return;
    setQ(text);
    setBusy(true);
    const r = await understandSearch(text, specialties, cities);
    setBusy(false);
    setGot(r);
    setSpecialty(r.specialty);
    setCity(r.city);
    setSort(r.sort);
  };

  const next = (id: string) => store.nextFree(id) ?? Infinity;
  const list = store.state.doctors
    .filter((d) => (!specialty || d.specialty === specialty) && (!city || d.city === city))
    .sort((a, b) => (sort === 'fee' ? a.fee - b.fee : sort === 'soonest' ? next(a.id) - next(b.id) : store.ratingOf(b.id).avg - store.ratingOf(a.id).avg));
  const ads = store.adsFor(store.patient(patientId).governorate);
  const best = list[0] && store.nextFree(list[0].id);

  return (
    <>
      <h1>حجز موعد</h1>
      <p className="mute" style={{ margin: 0 }}>
        هذه معاينة لشاشة الحجز في تطبيق المريض، على نفس بيانات الداشبورد: غيّر مواعيد د. سامح من حسابه، وارجع هنا تشوف التغيير.
      </p>
      <div className="card stack">
        <h3>✨ قول اللي محتاجه بكلامك</h3>
        <form className="row" onSubmit={(e) => { e.preventDefault(); void ask(); }}>
          <input className="input" style={{ flex: 1, minWidth: 220 }} value={q} onChange={(e) => setQ(e.target.value)} placeholder="مثال: عايز دكتور باطنة أقرب موعد في المنصورة" aria-label="البحث الذكي" />
          <button className="btn primary" disabled={busy}>{busy ? 'بيفهم…' : 'دوّر'}</button>
        </form>
        <div className="row">
          {['دكتور باطنة أقرب موعد', 'ابني عنده سخونية', 'أرخص دكتور جلدية', 'دكتور قلب في طنطا'].map((x) => (
            <button key={x} className="btn sm" onClick={() => void ask(x)}>{x}</button>
          ))}
        </div>
        {got && (
          <div className="alert info stack" style={{ gap: 6 }}>
            <div>
              فهمت: {got.specialty ? <Chip tone="info">{got.specialty}</Chip> : <Chip>تخصص غير محدد</Chip>}{' '}
              {got.city && <Chip tone="info">{got.city}</Chip>}{' '}
              <Chip tone="info">{{ soonest: 'أقرب موعد', fee: 'الأرخص', rating: 'الأعلى تقييماً' }[got.sort]}</Chip>{' '}
              <span className="small mute">{got.by === 'ai' ? '(بالذكاء الاصطناعي)' : '(بقواعد الكلمات)'}</span>
            </div>
            {got.from_symptom && <div className="small">ده اقتراح للتخصص المناسب حسب كلامك، مش تشخيص. الطبيب هو اللي يحدد.</div>}
            {list[0] && best && (
              <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => setDoctorId(list[0].id)}>
                احجز {list[0].name} · {fmtDayTime(best)}
              </button>
            )}
          </div>
        )}
      </div>
      {ads.length > 0 && (
        <div className="grid g2">
          {ads.map((a) => (
            <div key={a.id} className="card flat stack" style={{ gap: 4 }}>
              <div className="row"><Chip tone="warn">إعلان</Chip><span className="small mute">{a.ownerName}</span></div>
              <b>{a.title}</b>
              <span className="small">{a.body}</span>
            </div>
          ))}
        </div>
      )}
      <div className="row">
        <button className={`btn sm ${specialty === null ? 'primary' : ''}`} onClick={() => setSpecialty(null)}>كل التخصصات</button>
        {specialties.map((x) => <button key={x} className={`btn sm ${specialty === x ? 'primary' : ''}`} onClick={() => setSpecialty(x)}>{x}</button>)}
      </div>
      <div className="row">
        <select className="input" value={city ?? ''} onChange={(e) => setCity(e.target.value || null)} aria-label="المدينة" style={{ width: 'auto' }}>
          <option value="">كل المدن</option>
          {cities.map((c) => <option key={c} value={c}>{c}</option>)}
        </select>
        <select className="input" value={sort} onChange={(e) => setSort(e.target.value as SearchUnderstanding['sort'])} aria-label="الترتيب" style={{ width: 'auto' }}>
          <option value="rating">الأعلى تقييماً</option>
          <option value="soonest">أقرب موعد</option>
          <option value="fee">الأرخص</option>
        </select>
      </div>
      {!list.length && <Empty>مفيش دكاترة بالمواصفات دي.</Empty>}
      <div className="grid g2">
        {list.map((d) => {
          const nx = store.nextFree(d.id);
          const r = store.ratingOf(d.id);
          return (
            <button key={d.id} className="acc" onClick={() => setDoctorId(d.id)}>
              <span style={{ flex: 1 }}>
                <b style={{ fontSize: 17 }}>{d.name}</b> <Chip tone="info">{d.specialty}</Chip>
                <div className="small"><Stars value={r.avg} /> {r.count ? `${r.avg.toFixed(1)} (${r.count} تقييم)` : 'لا توجد تقييمات'}</div>
                <div className="small mute">{d.clinic} · {d.city} · الكشف {money(d.fee)}</div>
                <div className="small" style={{ marginTop: 4 }}>{nx ? <>أقرب موعد: <b>{fmtDayTime(nx)}</b></> : <span className="mute">لا توجد مواعيد متاحة قريباً</span>}</div>
              </span>
            </button>
          );
        })}
      </div>
    </>
  );
}

function DoctorSlots({ doctorId, onBack }: { doctorId: string; onBack: () => void }) {
  const store = useStore();
  const patientId = usePatientId();
  const d = store.doctor(doctorId);
  const now = new Date();
  const days = Array.from({ length: 14 }, (_, i) => new Date(now.getFullYear(), now.getMonth(), now.getDate() + i).getTime());
  const firstOpen = days.find((x) => store.freeSlots(doctorId, x).length) ?? days[0];
  const [day, setDay] = useState(firstOpen);
  const [chosen, setChosen] = useState<number | null>(null);
  const [conflict, setConflict] = useState<{ message: string; suggestion?: number } | null>(null);
  const view = store.slotsView(doctorId, day);
  const free = view.filter((v) => v.free).length;
  const working = store.isWorkingDay(doctorId, day);

  const confirm = (at: number) => {
    try {
      store.book(patientId, doctorId, at);
      setChosen(null);
      toast(`تم حجز موعدك ${fmtDayTime(at)} مع ${d.name}`);
      onBack();
    } catch (e) {
      if (!(e instanceof RuleError)) throw e;
      setChosen(null);
      setConflict({ message: e.message, suggestion: store.nextFree(doctorId, at) });
    }
  };

  return (
    <>
      <div>
        <button className="btn sm" onClick={onBack}>→ رجوع</button>
        <h1 style={{ marginTop: 10 }}>{d.name}</h1>
        <p className="mute" style={{ margin: 0 }}>{d.specialty} · {d.clinic}، {d.address}، {d.city} · الكشف {money(d.fee)} يُدفع في العيادة</p>
        <div className="small"><Stars value={store.ratingOf(doctorId).avg} /> {store.ratingOf(doctorId).count} تقييم من مرضى زاروا الطبيب فعلاً</div>
      </div>
      {store.reviewsOf(doctorId).length > 0 && (
        <div className="card flat stack" style={{ gap: 6 }}>
          <h3>آراء المرضى</h3>
          {store.reviewsOf(doctorId).slice(0, 4).map((r) => (
            <div key={r.id} className="small"><Stars value={r.stars} /> {r.text || 'بدون تعليق'}</div>
          ))}
        </div>
      )}
      <div className="card stack">
        <h3>اختر اليوم</h3>
        <div className="days">
          {days.map((x) => {
            const n = store.freeSlots(doctorId, x).length;
            const open = store.isWorkingDay(doctorId, x);
            return (
              <button key={x} className={`day ${!open ? 'off' : ''}`} style={{ outline: x === day ? '2px solid var(--brand)' : undefined }} onClick={() => setDay(x)}>
                <b>{fmtDay(x)}</b>
                <div className="small">{!open ? 'العيادة مغلقة' : n ? `${n} موعد متاح` : 'كامل العدد'}</div>
              </button>
            );
          })}
        </div>
      </div>
      <div className="card stack">
        <div className="spread"><h3>المواعيد – {fmtDay(day)}</h3>{working && <Chip tone={free ? 'good' : 'bad'}>{free ? `${free} متاح` : 'كامل العدد'}</Chip>}</div>
        {!working && <div className="alert warn">العيادة مغلقة في هذا اليوم.</div>}
        {working && !view.length && <div className="alert warn">انتهت مواعيد هذا اليوم.</div>}
        {working && view.length > 0 && !free && <div className="alert warn">كل مواعيد هذا اليوم محجوزة.</div>}
        {(!working || !free) && (() => {
          const next = store.nextFree(doctorId, day + DAY);
          return next ? <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => { setDay(new Date(new Date(next).setHours(0, 0, 0, 0)).getTime()); setChosen(next); }}>احجز أقرب موعد متاح: {fmtDayTime(next)}</button> : null;
        })()}
        <div className="slots" style={{ gap: 8 }}>
          {view.map((v) => (
            <button key={v.at} className={`btn sm ${v.free ? '' : 'slot taken'}`} disabled={!v.free} onClick={() => setChosen(v.at)}
              aria-label={v.free ? `حجز ${fmtTime(v.at)}` : `${fmtTime(v.at)} محجوز`} style={{ minWidth: 92 }}>
              {fmtTime(v.at)}{!v.free && <div style={{ fontSize: 11 }}>محجوز</div>}
            </button>
          ))}
        </div>
        <p className="small mute" style={{ margin: 0 }}>المواعيد المشطوبة محجوزة لمرضى آخرين.</p>
      </div>
      {chosen !== null && (
        <Modal title="تأكيد الحجز" onClose={() => setChosen(null)}>
          <Info label="الطبيب">{d.name}</Info>
          <Info label="الموعد"><b>{fmtDayTime(chosen)}</b></Info>
          <Info label="المكان">{d.clinic}، {d.address}، {d.city}</Info>
          <Info label="الكشف">{money(d.fee)} يُدفع في العيادة</Info>
          <button className="btn primary" onClick={() => confirm(chosen)}>تأكيد الحجز</button>
          <button className="btn sm" style={{ alignSelf: 'flex-start' }} onClick={() => {
            const other = store.state.patients.find((p) => p.id !== patientId && !store.appointmentsOn(doctorId, chosen).some((a) => a.patientId === p.id))!;
            guarded(() => store.book(other.id, doctorId, chosen), 'محاكاة: مريض تاني حجز الموعد ده. اضغط "تأكيد الحجز" وشوف اللي هيحصل');
          }}>للتجربة: خلّي مريض تاني يحجز الموعد ده قبلك</button>
        </Modal>
      )}
      {conflict && (
        <Modal title="الموعد اتحجز" onClose={() => setConflict(null)}>
          <div className="alert warn">{conflict.message}</div>
          {conflict.suggestion ? (
            <>
              <p style={{ margin: 0 }}>أقرب موعد متاح: <b>{fmtDayTime(conflict.suggestion)}</b></p>
              <div className="row">
                <button className="btn primary" onClick={() => { const s = conflict.suggestion!; setConflict(null); confirm(s); }}>احجزه</button>
                <button className="btn" onClick={() => setConflict(null)}>اختار موعد تاني</button>
              </div>
            </>
          ) : <p>لا توجد مواعيد متاحة قريباً عند هذا الطبيب.</p>}
        </Modal>
      )}
    </>
  );
}

function Mine() {
  const store = useStore();
  const patientId = usePatientId();
  const [rating, setRating] = useState<string | null>(null);
  const [stars, setStars] = useState(0);
  const [text, setText] = useState('');
  const list = store.state.appointments.filter((a) => a.patientId === patientId).sort((a, b) => b.start - a.start);
  if (!list.length) return <Empty>لا توجد مواعيد.</Empty>;
  const label = { booked: 'محجوز', arrived: 'وصلت العيادة', done: 'تم الكشف', cancelled: 'ملغي', no_show: 'لم تحضر' } as const;
  const tone = { booked: 'info', arrived: 'warn', done: 'good', cancelled: 'bad', no_show: 'neutral' } as const;
  return (
    <>
      <h1>مواعيدي</h1>
      <div className="card flat">
        {list.map((a) => (
          <div className="item" key={a.id} style={{ cursor: 'default' }}>
            <span style={{ flex: 1 }}>
              <b>{store.doctor(a.doctorId).name}</b>
              <div className="small mute">{fmtDayTime(a.start)} · {store.doctor(a.doctorId).clinic}</div>
            </span>
            <Chip tone={tone[a.status]}>{label[a.status]}</Chip>
            {a.status === 'done' && !store.state.reviews.some((r) => r.appointmentId === a.id) && (
              <button className="btn sm" onClick={() => { setRating(a.id); setStars(0); setText(''); }}>قيّم الزيارة</button>
            )}
            {a.status === 'booked' && a.start > Date.now() && (
              <button className="btn sm danger" onClick={() => guarded(() => store.cancelByPatient(a.id, patientId), 'تم إلغاء الموعد')}>إلغاء</button>
            )}
          </div>
        ))}
      </div>
      {rating && (
        <Modal title="قيّم زيارتك" onClose={() => setRating(null)}>
          <div style={{ fontSize: 30 }}><Stars value={stars} onPick={setStars} /></div>
          <textarea className="input" rows={3} value={text} onChange={(e) => setText(e.target.value)} placeholder="رأيك (اختياري)" />
          <p className="small mute" style={{ margin: 0 }}>التقييم بيظهر من غير اسمك، ومتاح بس للزيارات اللي تمت.</p>
          <button className="btn primary" disabled={!stars} onClick={() => { if (guarded(() => store.addReview(rating, stars, text), 'شكراً على تقييمك')) setRating(null); }}>إرسال</button>
        </Modal>
      )}
    </>
  );
}
