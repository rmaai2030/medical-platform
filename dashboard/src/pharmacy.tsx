import { useState } from 'react';
import { ProviderAds } from './ads';
import { Inbox } from './messages';
import { DRUGS } from './seed';
import type { DispenseAction, PharmacyOrderStatus, Prescription } from './types';
import type { Page } from './App';
import { Bars, Chip, Empty, Info, Kpi, RxChip, fmtDate, fmtDayTime, guarded, toast, useStore } from './ui';

export function pharmacyPages(): Page[] {
  return [
    { id: 'dispense', label: 'صرف روشتة', icon: 'rx', render: () => <Dispense /> },
    { id: 'incoming', label: 'طلبات المرضى', icon: 'list', render: () => <Incoming />, badge: (s) => s.state.pharmacyOrders.filter((o) => o.facilityId === s.current?.facilityId && o.status === 'sent').length },
    { id: 'messages', label: 'الرسائل', icon: 'msg', render: () => <PharmacyInbox />, badge: (s) => s.unanswered({ facilityId: s.current?.facilityId }) },
    { id: 'history', label: 'سجل الروشتات', icon: 'list', render: () => <History /> },
    { id: 'stock', label: 'المخزون والتوافر', icon: 'box', render: () => <Stock /> },
    { id: 'reports', label: 'التقارير', icon: 'chart', render: () => <Reports /> },
    { id: 'ads', label: 'الإعلانات', icon: 'msg', render: () => <ProviderAds /> },
  ];
}

const useFacilityId = () => useStore().current!.facilityId!;

function PharmacyInbox() {
  return <Inbox facilityId={useFacilityId()} />;
}

const PO_LABEL: Record<PharmacyOrderStatus, string> = {
  sent: 'جديد', preparing: 'جاري التحضير', ready: 'جاهز للاستلام', delivering: 'خرج للتوصيل', done: 'تم التسليم', unavailable: 'غير متوفر',
};

/** Prescriptions patients sent from the app to be prepared or delivered. Payment is at the pharmacy. */
function Incoming() {
  const store = useStore();
  const facilityId = useFacilityId();
  const list = store.pharmacyOrdersOf(facilityId);
  return (
    <>
      <h1>طلبات المرضى</h1>
      <p className="mute small" style={{ margin: 0 }}>المريض بيبعت روشتته الإلكترونية أو صورة روشتة ورقية. الدفع عند الاستلام، والصرف الفعلي يتسجل من «صرف روشتة».</p>
      {!list.length && <Empty>لا توجد طلبات.</Empty>}
      {list.map((o) => {
        const rx = o.rxId ? store.rx(o.rxId) : undefined;
        const next: PharmacyOrderStatus | null = o.status === 'sent' ? 'preparing' : o.status === 'preparing' ? (o.delivery ? 'delivering' : 'ready') : o.status === 'ready' || o.status === 'delivering' ? 'done' : null;
        return (
          <div key={o.id} className="card stack" style={{ gap: 6 }}>
            <div className="spread">
              <span><b>{store.patient(o.patientId).name}</b> <span className="small mute">· {fmtDayTime(o.at)}</span></span>
              <Chip tone={o.status === 'unavailable' ? 'bad' : o.status === 'done' ? 'good' : 'info'}>{PO_LABEL[o.status]}</Chip>
            </div>
            {rx ? <div>روشتة إلكترونية <span className="code">{rx.code}</span>: {rx.items.map((i) => i.name).join('، ')}</div>
              : <div className="alert warn small">صورة روشتة ورقية: {o.photoNote}. راجع الأصل عند التسليم.</div>}
            <div className="small">{o.delivery ? `توصيل: ${o.address}` : 'استلام من الصيدلية'}</div>
            <div className="row">
              {next && <button className="btn primary sm" onClick={() => store.setPharmacyOrder(o.id, next)}>{PO_LABEL[next]}</button>}
              {o.status === 'sent' && <button className="btn sm danger" onClick={() => store.setPharmacyOrder(o.id, 'unavailable')}>غير متوفر</button>}
            </div>
          </div>
        );
      })}
    </>
  );
}

function Dispense() {
  const store = useStore();
  const facilityId = useFacilityId();
  const [code, setCode] = useState('');
  const [rxId, setRxId] = useState<string | null>(null);
  const open = store.state.prescriptions.filter((r) => !store.isClosed(r));

  const lookup = (c = code) => {
    const rx = store.openByCode(c, facilityId);
    if (!rx) return toast('لا توجد روشتة بهذا الرقم. راجع الرقم مع المريض.', true);
    setRxId(rx.id);
    setCode('');
  };

  if (rxId) return <DispenseRx rx={store.rx(rxId)!} onBack={() => setRxId(null)} />;

  return (
    <>
      <h1>صرف روشتة</h1>
      <div className="card stack">
        <label className="f">رقم الروشتة أو مسح الـ QR
          <div className="row">
            <input dir="ltr" autoFocus placeholder="RX-XXXX-XXXX" value={code} onChange={(e) => setCode(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && lookup()} style={{ maxWidth: 320 }} />
            <button className="btn primary" onClick={() => lookup()}>فتح الروشتة</button>
          </div>
        </label>
        <p className="small mute" style={{ margin: 0 }}>قارئ الباركود والـ QR الموصّل بالكمبيوتر يكتب الرقم في الخانة مباشرة. الرمز في تطبيق المريض يتغير كل دقيقة، فصورة الشاشة القديمة لا تُقبل.</p>
      </div>
      {open.length > 0 && (
        <div className="card flat">
          <div style={{ padding: '14px 16px' }}>
            <h2>للتجربة: روشتات مفتوحة</h2>
            <p className="small mute" style={{ margin: 0 }}>في الواقع الصيدلية لا ترى هذه القائمة؛ المريض يعرض الرمز. موجودة هنا لتسهيل التجربة.</p>
          </div>
          {open.map((rx) => (
            <button className="item" key={rx.id} onClick={() => lookup(rx.code)}>
              <span className="code">{rx.code}</span>
              <span style={{ flex: 1 }}>{store.patient(rx.patientId).name} <span className="mute small">· {store.doctor(rx.doctorId).name}</span></span>
              <RxChip s={rx.status} />
            </button>
          ))}
        </div>
      )}
    </>
  );
}

function DispenseRx({ rx, onBack }: { rx: Prescription; onBack: () => void }) {
  const store = useStore();
  const facilityId = useFacilityId();
  const [qty, setQty] = useState<Record<number, number>>({});
  const [sub, setSub] = useState<Record<number, string>>({});
  const [na, setNa] = useState<Record<number, boolean>>({});
  const p = store.patient(rx.patientId);
  const d = store.doctor(rx.doctorId);
  const closed = store.isClosed(rx);

  const confirm = () => {
    const actions: Record<number, DispenseAction> = {};
    rx.items.forEach((_, i) => {
      if ((qty[i] ?? 0) > 0 || na[i]) actions[i] = { qty: qty[i] ?? 0, substitute: sub[i] || undefined, unavailable: na[i] };
    });
    if (guarded(() => store.dispense(rx.id, facilityId, actions), 'تم تسجيل الصرف')) {
      setQty({});
      setSub({});
      setNa({});
    }
  };

  return (
    <>
      <div className="spread">
        <div>
          <button className="btn sm" onClick={onBack}>→ رجوع</button>
          <h1 style={{ marginTop: 10 }}>روشتة <span className="code">{rx.code}</span></h1>
        </div>
        <RxChip s={rx.status} />
      </div>
      <div className="grid g2">
        <div className="card stack" style={{ gap: 4 }}>
          <Info label="المريض">{p.name} ({store.age(p)} سنة)</Info>
          {p.allergies.length > 0 && <Info label="حساسية"><Chip tone="bad">{p.allergies.join('، ')}</Chip></Info>}
          <Info label="الطبيب">{d.name} · {d.specialty}</Info>
          <Info label="التاريخ">{fmtDate(rx.issuedAt)} · صالحة حتى {fmtDate(rx.expiresAt)}</Info>
          {rx.notes && <Info label="ملاحظات الطبيب">{rx.notes}</Info>}
          <p className="small mute" style={{ margin: '6px 0 0' }}>الصيدلية ترى بيانات الروشتة فقط، وليس الملف الطبي للمريض.</p>
        </div>
        <div className="card stack">
          <h3>سجل الصرف</h3>
          {!rx.events.length && <p className="mute" style={{ margin: 0 }}>لا يوجد.</p>}
          {[...rx.events].reverse().map((e, i) => (
            <div key={i} className="small"><b>{e.summary}</b><div className="mute">{store.facility(e.facilityId).name} · {fmtDayTime(e.at)}</div></div>
          ))}
        </div>
      </div>
      <div className="card flat scroll">
        <table>
          <thead><tr><th>الدواء</th><th>الجرعة</th><th>المطلوب</th><th>صُرف</th>{!closed && <><th>يُصرف الآن</th><th>بديل</th><th>غير متوفر</th></>}</tr></thead>
          <tbody>
            {rx.items.map((it, i) => {
              const remaining = it.qty - it.dispensed;
              const alts = it.substitution ? store.alternatives(it) : [];
              return (
                <tr key={i}>
                  <td>
                    <b className="ltr">{it.name}</b>
                    <div className="row" style={{ gap: 4, marginTop: 4 }}>
                      {it.manual && <Chip tone="warn">مكتوب يدوياً – راجعه</Chip>}
                      <Chip tone={it.substitution ? 'neutral' : 'warn'}>{it.substitution ? 'مسموح بالبديل' : 'بدون بديل'}</Chip>
                      {it.drugId && !store.inStock(facilityId, it.drugId) && <Chip tone="bad">غير متوفر في مخزونك</Chip>}
                    </div>
                  </td>
                  <td className="small">{it.dose} · {it.frequency} · {it.duration}{it.instructions ? ` · ${it.instructions}` : ''}</td>
                  <td>{it.qty}</td>
                  <td>{it.dispensed}{it.dispensedAs ? <div className="small mute ltr">({it.dispensedAs})</div> : null}{it.unavailable && remaining > 0 ? <div><Chip tone="bad">لم يتوفر</Chip></div> : null}</td>
                  {!closed && (
                    <>
                      <td>{remaining > 0 ? (
                        <input type="number" min={0} max={remaining} value={qty[i] ?? 0} aria-label={`الكمية المصروفة من ${it.name}`}
                          onChange={(e) => setQty({ ...qty, [i]: Math.max(0, Math.min(remaining, Number(e.target.value) || 0)) })} style={{ width: 72 }} />
                      ) : <Chip tone="good">مكتمل</Chip>}</td>
                      <td>{remaining > 0 && alts.length > 0 ? (
                        <select value={sub[i] ?? ''} onChange={(e) => setSub({ ...sub, [i]: e.target.value })} aria-label="بديل">
                          <option value="">نفس الدواء</option>
                          {alts.map((a) => <option key={a.id} value={`${a.trade} ${a.strength}`}>{a.trade} {a.strength}</option>)}
                        </select>
                      ) : <span className="mute small">{it.substitution ? 'لا بدائل مطابقة' : '—'}</span>}</td>
                      <td>{remaining > 0 && <input type="checkbox" checked={!!na[i]} onChange={(e) => { setNa({ ...na, [i]: e.target.checked }); if (e.target.checked) setQty({ ...qty, [i]: 0 }); }} aria-label="غير متوفر" />}</td>
                    </>
                  )}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {!closed && <button className="btn primary" style={{ minHeight: 52, alignSelf: 'flex-start' }} onClick={confirm}>تسجيل الصرف</button>}
    </>
  );
}

function History() {
  const store = useStore();
  const facilityId = useFacilityId();
  const list = store.prescriptionsSeenBy(facilityId);
  return (
    <>
      <h1>سجل الروشتات</h1>
      {!list.length ? <Empty>لم تتعامل مع روشتات بعد.</Empty> : (
        <div className="card flat scroll">
          <table>
            <thead><tr><th>الرقم</th><th>المريض</th><th>آخر إجراء</th><th>الحالة</th></tr></thead>
            <tbody>
              {list.map((rx) => {
                const last = rx.events.filter((e) => e.facilityId === facilityId).at(-1)!;
                return (
                  <tr key={rx.id}>
                    <td className="code">{rx.code}</td>
                    <td>{store.patient(rx.patientId).name}</td>
                    <td><span className="ltr">{last.summary}</span><div className="small mute">{fmtDayTime(last.at)}</div></td>
                    <td><RxChip s={rx.status} /></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}

function Stock() {
  const store = useStore();
  const facilityId = useFacilityId();
  const [q, setQ] = useState('');
  const list = DRUGS.filter((d) => !q || `${d.trade} ${d.ingredient}`.toLowerCase().includes(q.toLowerCase()));
  return (
    <>
      <h1>المخزون والتوافر</h1>
      <p className="mute" style={{ margin: 0 }}>تحديث يدوي للتوافر الآن؛ الربط مع برامج إدارة الصيدليات في مرحلة لاحقة.</p>
      <input placeholder="بحث بالاسم أو المادة الفعالة" dir="ltr" value={q} onChange={(e) => setQ(e.target.value)} style={{ maxWidth: 360 }} />
      <div className="card flat scroll">
        <table>
          <thead><tr><th>الدواء</th><th>المادة الفعالة</th><th>الشكل</th><th>متوفر</th></tr></thead>
          <tbody>
            {list.map((d) => (
              <tr key={d.id}>
                <td className="ltr"><b>{d.trade} {d.strength}</b></td>
                <td className="ltr">{d.ingredient}</td>
                <td>{d.form}</td>
                <td><label className="check"><input type="checkbox" checked={store.inStock(facilityId, d.id)} onChange={(e) => store.setStock(facilityId, d.id, e.target.checked)} />{store.inStock(facilityId, d.id) ? 'متوفر' : <Chip tone="bad">غير متوفر</Chip>}</label></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function Reports() {
  const store = useStore();
  const facilityId = useFacilityId();
  const seen = store.prescriptionsSeenBy(facilityId);
  const full = seen.filter((r) => r.status === 'dispensed').length;
  const events = seen.flatMap((r) => r.events.filter((e) => e.facilityId === facilityId));
  const asked: Record<string, number> = {};
  const missing: Record<string, number> = {};
  for (const r of seen) for (const i of r.items) {
    asked[i.name] = (asked[i.name] ?? 0) + 1;
    if (i.unavailable) missing[i.name] = (missing[i.name] ?? 0) + 1;
  }
  const rows = (m: Record<string, number>) => Object.entries(m).map(([label, value]) => ({ label, value })).sort((a, b) => b.value - a.value).slice(0, 6);
  return (
    <>
      <h1>التقارير</h1>
      <div className="kpis">
        <Kpi value={seen.length} label="روشتات مستلمة" />
        <Kpi value={full} label="صُرفت بالكامل" />
        <Kpi value={events.length} label="عمليات صرف" />
        <Kpi value={seen.length ? `${Math.round((full / seen.length) * 100)}%` : '—'} label="نسبة التنفيذ الكامل" />
      </div>
      <div className="grid g2">
        <div className="card stack"><h3>الأدوية الأكثر طلباً</h3><Bars rows={rows(asked)} /></div>
        <div className="card stack"><h3>الأدوية غير المتوفرة</h3><Bars rows={rows(missing)} /></div>
      </div>
    </>
  );
}
