import { useEffect, useRef, useState } from 'react';
import { aiErrorText, extractLabValues, getSample, makeSampleReport, namesMatch } from './ai';
import { ProviderAds } from './ads';
import { ResultView } from './doctor';
import { LAB_TESTS, RADIOLOGY_TESTS } from './seed';
import type { Order, OrderStatus, ResultRow } from './types';
import { ORDER_STATUS, orderFlow } from './types';
import type { Page } from './App';
import { Bars, Chip, Empty, Info, Kpi, Modal, OrderChip, fmtDay, fmtDayTime, guarded, money, toThumbnail, useStore } from './ui';

export function centerPages(type: 'lab' | 'radiology'): Page[] {
  return [
    { id: 'orders', label: 'الطلبات', icon: 'list', render: () => <Orders type={type} /> },
    { id: 'catalog', label: type === 'lab' ? 'التحاليل والأسعار' : 'الأشعة والأسعار', icon: 'box', render: () => <Catalog type={type} /> },
    { id: 'reports', label: 'التقارير', icon: 'chart', render: () => <Reports /> },
    { id: 'ads', label: 'الإعلانات', icon: 'msg', render: () => <ProviderAds /> },
  ];
}

const useFacilityId = () => useStore().current!.facilityId!;

const GROUPS: { id: string; label: string; has: (s: OrderStatus) => boolean }[] = [
  { id: 'new', label: 'جديدة', has: (s) => s === 'fresh' },
  { id: 'work', label: 'قيد التنفيذ', has: (s) => ['accepted', 'scheduled', 'sample', 'processing'].includes(s) },
  { id: 'ready', label: 'جاهزة', has: (s) => s === 'ready' },
  { id: 'cancelled', label: 'ملغاة', has: (s) => s === 'cancelled' },
];

function Orders({ type }: { type: 'lab' | 'radiology' }) {
  const store = useStore();
  const facilityId = useFacilityId();
  const [group, setGroup] = useState('new');
  const [open, setOpen] = useState<string | null>(null);
  const [walkIn, setWalkIn] = useState(false);
  const all = store.ordersOf(facilityId);
  if (open) return <Process orderId={open} onBack={() => setOpen(null)} />;
  const g = GROUPS.find((x) => x.id === group)!;
  const list = all.filter((o) => g.has(o.status));
  return (
    <>
      <div className="spread">
        <h1>{type === 'lab' ? 'طلبات التحاليل' : 'طلبات الأشعة'}</h1>
        <button className="btn primary" onClick={() => setWalkIn(true)}>+ مريض في الفرع</button>
      </div>
      {(() => {
        const now = new Date();
        const homes = all.filter((o) => o.homeAddress && o.status === 'scheduled' && o.scheduledAt && new Date(o.scheduledAt).toDateString() === now.toDateString())
          .sort((a, b) => (a.scheduledAt ?? 0) - (b.scheduledAt ?? 0));
        if (!homes.length) return null;
        return (
          <div className="card flat">
            <h2 style={{ padding: '14px 16px' }}>🚗 زيارات سحب من البيوت النهارده ({homes.length})</h2>
            {homes.map((o) => (
              <div key={o.id} className="item" role="button" tabIndex={0} onClick={() => setOpen(o.id)} onKeyDown={(e) => e.key === 'Enter' && setOpen(o.id)}>
                <span className="time">{fmtDayTime(o.scheduledAt!).split(' · ')[1]}</span>
                <span style={{ flex: 1 }}><b>{store.patient(o.patientId).name}</b><div className="small mute">{o.homeAddress} · {o.tests.join('، ')}</div></span>
              </div>
            ))}
          </div>
        );
      })()}
      {walkIn && <WalkIn type={type} onClose={() => setWalkIn(false)} onOpen={(id) => { setWalkIn(false); setGroup('work'); setOpen(id); }} />}
      <div className="kpis">
        {GROUPS.map((x) => (
          <button key={x.id} className="kpi" style={{ cursor: 'pointer', textAlign: 'start', outline: group === x.id ? '2px solid var(--brand)' : undefined }} onClick={() => setGroup(x.id)}>
            <div className="v">{all.filter((o) => x.has(o.status)).length}</div>
            <div className="l">{x.label}</div>
          </button>
        ))}
      </div>
      {!list.length ? <Empty>لا توجد طلبات {g.label}.</Empty> : (
        <div className="card flat scroll">
          <table>
            <thead><tr><th>رقم الطلب</th><th>المريض</th><th>المطلوب</th><th>طلبه</th><th>التاريخ</th><th>الحالة</th></tr></thead>
            <tbody>
              {list.map((o) => (
                <tr key={o.id} className="click" onClick={() => setOpen(o.id)}>
                  <td className="code">{o.code}</td>
                  <td><b>{store.patient(o.patientId).name}</b></td>
                  <td>{o.tests.join('، ')}</td>
                  <td>{o.doctorId ? store.doctor(o.doctorId).name : o.walkIn ? 'حضر للفرع' : 'حجز مباشر من المريض'}</td>
                  <td>{fmtDay(o.createdAt)}</td>
                  <td><OrderChip s={o.status} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}

function Process({ orderId, onBack }: { orderId: string; onBack: () => void }) {
  const store = useStore();
  const o = store.order(orderId)!;
  const p = store.patient(o.patientId);
  const flow = orderFlow(o.type);
  const idx = flow.indexOf(o.status);
  const canAdvance = idx >= 0 && idx < flow.length - 2;
  const canResult = idx >= 2 && o.status !== 'ready';
  return (
    <>
      <div className="spread">
        <div>
          <button className="btn sm" onClick={onBack}>→ رجوع</button>
          <h1 style={{ marginTop: 10 }}>{p.name} · <span className="code">{o.code}</span></h1>
        </div>
        <OrderChip s={o.status} />
      </div>
      <div className="grid g2">
        <div className="card stack" style={{ gap: 4 }}>
          <Info label="المريض">{p.name} · {store.age(p)} سنة · {p.gender === 'male' ? 'ذكر' : 'أنثى'}</Info>
          {o.type === 'radiology' && p.allergies.length > 0 && <Info label="حساسية"><Chip tone="bad">{p.allergies.join('، ')}</Chip></Info>}
          <Info label="المطلوب">{o.tests.join('، ')}</Info>
          <Info label="طلبه">{o.doctorId ? store.doctor(o.doctorId).name : 'المريض مباشرة'}</Info>
          {o.scheduledAt && <Info label="الموعد">{fmtDayTime(o.scheduledAt)}</Info>}
          <p className="small mute" style={{ margin: '6px 0 0' }}>المركز يرى بيانات الطلب فقط، وليس الملف الطبي للمريض.</p>
        </div>
        <div className="card stack">
          <h3>مراحل الطلب</h3>
          <div className="row" style={{ gap: 6 }}>
            {flow.map((s, i) => (
              <Chip key={s} tone={o.status === 'cancelled' ? 'neutral' : i < idx || o.status === 'ready' ? 'good' : i === idx ? 'info' : 'neutral'}>
                {i < idx || o.status === 'ready' ? '✓ ' : ''}{ORDER_STATUS[s]}
              </Chip>
            ))}
          </div>
          {o.status === 'cancelled' && <div className="alert bad">الطلب ملغي.</div>}
          {canAdvance && (
            <div className="row">
              <button className="btn primary" onClick={() => guarded(() => store.advanceOrder(o.id))}>الانتقال إلى: {ORDER_STATUS[flow[idx + 1]]}</button>
              <button className="btn danger" onClick={() => guarded(() => store.cancelOrder(o.id), 'تم إلغاء الطلب')}>إلغاء الطلب</button>
            </div>
          )}
          {o.status !== 'cancelled' && !canResult && o.status !== 'ready' && <p className="small mute" style={{ margin: 0 }}>إدخال النتيجة يُتاح بعد تحديد الموعد.</p>}
        </div>
      </div>
      {canResult && (o.type === 'lab' ? <LabResultEntry o={o} /> : <RadiologyReport o={o} />)}
      {o.status === 'ready' && (
        <div className="card stack">
          <div className="alert good">النتيجة وصلت للمريض{o.doctorId ? ' والطبيب' : ''}.</div>
          <ResultView o={o} />
        </div>
      )}
    </>
  );
}

const emptyRow = (test = ''): ResultRow => ({ test, value: '', unit: '', range: '', flag: 'unknown' });

function LabResultEntry({ o }: { o: Order }) {
  const store = useStore();
  const p = store.patient(o.patientId);
  const [rows, setRows] = useState<ResultRow[]>(() => [emptyRow()]);
  const [image, setImage] = useState<Blob | null>(null);
  const [preview, setPreview] = useState<string>('');
  const [thumb, setThumb] = useState<string>('');
  const [aiOk, setAiOk] = useState<boolean | null>(null);
  const [busy, setBusy] = useState(false);
  const [aiUsed, setAiUsed] = useState(false);
  const [notes, setNotes] = useState<string[]>([]);
  const [mismatch, setMismatch] = useState<string | null>(null);
  const [reviewed, setReviewed] = useState(false);
  const [critical, setCritical] = useState(false);
  const [err, setErr] = useState('');
  const ctl = useRef<AbortController | null>(null);

  useEffect(() => {
    let live = true;
    getSample().then((s) => live && setAiOk(!!s));
    return () => {
      live = false;
      ctl.current?.abort();
    };
  }, []);
  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview); }, [preview]);

  const useImage = async (b: Blob) => {
    setImage(b);
    setPreview(URL.createObjectURL(b));
    setThumb(await toThumbnail(b));
    setNotes([]);
    setMismatch(null);
    setErr('');
  };

  const extract = async () => {
    if (!image) return;
    setBusy(true);
    setErr('');
    ctl.current = new AbortController();
    try {
      const out = await extractLabValues(image, { tests: o.tests }, ctl.current.signal);
      if (!out.rows.length) {
        setErr('لم نجد قيماً في الصورة. أدخلها يدوياً.');
      } else {
        setRows(out.rows);
        setAiUsed(true);
        setReviewed(false);
      }
      setNotes(out.warnings);
      const match = namesMatch(out.patient_name, p.name);
      setMismatch(match === false ? out.patient_name : null);
    } catch (e) {
      if ((e as { code?: string })?.code !== 'cancelled') setErr(aiErrorText(e));
    } finally {
      setBusy(false);
    }
  };

  const update = (i: number, k: keyof ResultRow, v: string) => {
    setRows(rows.map((r, j) => (j === i ? { ...r, [k]: v } : r)));
    setReviewed(false);
  };

  const submit = () => {
    if (mismatch) {
      setErr('اسم المريض على التقرير مختلف. تأكد من التقرير أو اضغط "التقرير صحيح" قبل الإرسال.');
      return;
    }
    guarded(() => store.submitLabResult(o.id, rows, { images: thumb ? [thumb] : [], aiAssisted: aiUsed, reviewed, critical }), critical && o.doctorId ? 'وصلت النتيجة، واتبعت تنبيه عاجل للطبيب' : 'وصلت النتيجة للمريض والطبيب');
  };

  return (
    <div className="card stack">
      <h2>إدخال النتيجة</h2>
      <div className="ai stack">
        <div className="spread">
          <div>
            <h3>قراءة صورة النتيجة بالذكاء الاصطناعي</h3>
            <p className="small" style={{ margin: 0 }}>ارفع صورة التقرير، والذكاء الاصطناعي يملأ الجدول. أنت تراجع وتصحح قبل الإرسال.</p>
          </div>
          {aiOk === false && <Chip tone="warn">غير متاح في هذا العرض</Chip>}
        </div>
        <div className="row">
          <label className="btn">
            رفع صورة النتيجة
            <input type="file" accept="image/jpeg,image/png,image/webp" hidden onChange={(e) => e.target.files?.[0] && useImage(e.target.files[0])} />
          </label>
          <button className="btn" onClick={async () => useImage(await makeSampleReport(p.name, store.facility(o.facilityId).name, o.tests))}>
            جرّب بصورة تقرير وهمية
          </button>
          {image && aiOk && !busy && <button className="btn primary" onClick={extract}>استخراج القيم</button>}
          {busy && <><span className="mute">جاري القراءة… قد تأخذ حتى دقيقة</span><button className="btn sm" onClick={() => ctl.current?.abort()}>إيقاف</button></>}
        </div>
        <p className="small mute" style={{ margin: 0 }}>
          في هذه النسخة التجريبية لا ترفع تحليلاً لمريض حقيقي. في التشغيل الفعلي تُحذف بيانات المريض من الصورة قبل القراءة، أو تتم القراءة على خوادم داخل مصر، حسب المراجعة القانونية. ملفات PDF تُقرأ في النسخة الكاملة.
        </p>
        {preview && <img src={preview} className="preview" alt="صورة النتيجة المرفوعة" />}
        {mismatch && (
          <div className="alert bad spread">
            <span>⚠ الاسم على التقرير ({mismatch}) لا يطابق صاحب الطلب ({p.name}). تأكد إنك رفعت التقرير الصحيح.</span>
            <button className="btn sm" onClick={() => { setMismatch(null); setErr(''); }}>التقرير صحيح</button>
          </div>
        )}
        {notes.map((n, i) => <div key={i} className="alert warn">{n}</div>)}
        {err && <div className="alert bad">{err}</div>}
      </div>

      <div className="spread">
        <h3>القيم {aiUsed && <Chip tone="info">مستخرجة بالذكاء الاصطناعي – راجعها</Chip>}</h3>
        <button className="btn sm" onClick={() => setRows([...rows, emptyRow()])}>+ سطر</button>
      </div>
      <div className="scroll">
        <table>
          <thead><tr><th>التحليل</th><th>القيمة</th><th>الوحدة</th><th>المعدل الطبيعي</th><th>التقييم</th><th></th></tr></thead>
          <tbody>
            {rows.map((r, i) => (
              <tr key={i}>
                <td><input dir="ltr" value={r.test} onChange={(e) => update(i, 'test', e.target.value)} aria-label="التحليل" list="lab-tests" /></td>
                <td><input dir="ltr" value={r.value} onChange={(e) => update(i, 'value', e.target.value)} aria-label="القيمة" style={{ width: 90 }} /></td>
                <td><input dir="ltr" value={r.unit} onChange={(e) => update(i, 'unit', e.target.value)} aria-label="الوحدة" style={{ width: 100 }} /></td>
                <td><input dir="ltr" value={r.range} onChange={(e) => update(i, 'range', e.target.value)} aria-label="المعدل الطبيعي" style={{ width: 130 }} /></td>
                <td>
                  <select value={r.flag} onChange={(e) => update(i, 'flag', e.target.value)} aria-label="التقييم" style={{ width: 110 }}>
                    <option value="normal">طبيعي</option>
                    <option value="high">مرتفع</option>
                    <option value="low">منخفض</option>
                    <option value="unknown">—</option>
                  </select>
                </td>
                <td><button className="btn sm danger" onClick={() => setRows(rows.filter((_, j) => j !== i))} aria-label="حذف السطر">✕</button></td>
              </tr>
            ))}
          </tbody>
        </table>
        <datalist id="lab-tests">{LAB_TESTS.map((t) => <option key={t} value={t} />)}</datalist>
      </div>
      <label className="check">
        <input type="checkbox" checked={reviewed} onChange={(e) => setReviewed(e.target.checked)} />
        راجعت كل القيم مع التقرير الأصلي، وهي صحيحة
      </label>
      {o.doctorId && (
        <label className="check">
          <input type="checkbox" checked={critical} onChange={(e) => setCritical(e.target.checked)} />
          فيه قيمة حرجة: نبّه الطبيب فوراً ({store.doctor(o.doctorId).name})
        </label>
      )}
      {err && !image && <div className="alert bad">{err}</div>}
      <button className="btn primary" style={{ alignSelf: 'flex-start', minHeight: 52 }} onClick={submit} disabled={!reviewed}>إرسال النتيجة للمريض والطبيب</button>
    </div>
  );
}

function RadiologyReport({ o }: { o: Order }) {
  const store = useStore();
  const [report, setReport] = useState('');
  const [images, setImages] = useState<string[]>([]);
  const add = async (files: FileList | null) => {
    if (!files) return;
    const out: string[] = [];
    for (const f of Array.from(files).slice(0, 6)) out.push(await toThumbnail(f, 900));
    setImages([...images, ...out].slice(0, 6));
  };
  return (
    <div className="card stack">
      <h2>تقرير الأشعة</h2>
      <label className="f">التقرير والانطباع
        <textarea value={report} onChange={(e) => setReport(e.target.value)} placeholder="الفحص: … النتيجة: … الانطباع: …" />
      </label>
      <div className="row">
        <label className="btn">إرفاق صور الأشعة<input type="file" accept="image/*" multiple hidden onChange={(e) => add(e.target.files)} /></label>
        <span className="small mute">صور JPG/PNG الآن؛ ربط ملفات DICOM وأنظمة PACS في مرحلة لاحقة.</span>
      </div>
      {images.length > 0 && <div className="row">{images.map((src, i) => <img key={i} src={src} className="thumb" alt={`صورة أشعة ${i + 1}`} />)}</div>}
      <button className="btn primary" style={{ alignSelf: 'flex-start', minHeight: 52 }} onClick={() => guarded(() => store.submitRadiologyReport(o.id, report, images), 'وصل التقرير للمريض والطبيب')}>إرسال التقرير</button>
    </div>
  );
}

function Catalog({ type }: { type: 'lab' | 'radiology' }) {
  const store = useStore();
  const facilityId = useFacilityId();
  const [name, setName] = useState('');
  const [price, setPrice] = useState('');
  const [tests, setTests] = useState<string[]>([]);
  const pkgs = store.packagesOf(facilityId);
  return (
    <>
      {type === 'lab' && (
        <>
          <h1>الباقات</h1>
          <div className="grid g2">
            {pkgs.map((p) => (
              <div key={p.id} className="card flat stack" style={{ gap: 4 }}>
                <div className="spread"><b>{p.name}</b><b>{money(p.price)}</b></div>
                <span className="small">{p.tests.join('، ')}</span>
                <span className="small mute">بدون الباقة: {money(p.tests.reduce((s, t) => s + store.priceOf(facilityId, t).price, 0))}</span>
                <button className="btn sm danger" style={{ alignSelf: 'flex-start' }} onClick={() => store.removePackage(p.id)}>حذف</button>
              </div>
            ))}
          </div>
          <div className="card stack">
            <h3>باقة جديدة</h3>
            <div className="row">
              <input placeholder="اسم الباقة" value={name} onChange={(e) => setName(e.target.value)} aria-label="اسم الباقة" style={{ flex: 2, minWidth: 180 }} />
              <input dir="ltr" placeholder="السعر" value={price} onChange={(e) => setPrice(e.target.value)} aria-label="السعر" style={{ flex: 1, minWidth: 100 }} />
            </div>
            <div className="row">
              {LAB_TESTS.map((t) => (
                <button key={t} className={`btn sm ${tests.includes(t) ? 'primary' : ''}`} onClick={() => setTests(tests.includes(t) ? tests.filter((x) => x !== t) : [...tests, t])}>{t}</button>
              ))}
            </div>
            <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => {
              if (guarded(() => store.addPackage(facilityId, name, tests, Number(price)), 'اتضافت الباقة وهتظهر للمرضى')) { setName(''); setPrice(''); setTests([]); }
            }}>إضافة الباقة</button>
          </div>
        </>
      )}
      <PriceTable type={type} facilityId={facilityId} />
    </>
  );
}

function Reports() {
  const store = useStore();
  const facilityId = useFacilityId();
  const all = store.ordersOf(facilityId);
  const counts: Record<string, number> = {};
  for (const o of all) for (const t of o.tests) counts[t] = (counts[t] ?? 0) + 1;
  const top = Object.entries(counts).map(([label, value]) => ({ label, value })).sort((a, b) => b.value - a.value);
  const ai = all.filter((o) => o.aiAssisted).length;
  return (
    <>
      <h1>التقارير</h1>
      <div className="kpis">
        <Kpi value={all.length} label="إجمالي الطلبات" />
        <Kpi value={all.filter((o) => o.status === 'ready').length} label="منفذة" />
        <Kpi value={all.filter((o) => !['ready', 'cancelled'].includes(o.status)).length} label="معلقة" />
        <Kpi value={all.filter((o) => o.status === 'cancelled').length} label="ملغاة" />
        <Kpi value={ai} label="نتائج بمساعدة AI" />
      </div>
      <div className="card stack"><h3>الأكثر طلباً</h3><Bars rows={top} /></div>
    </>
  );
}

/**
 * Someone at the desk without a booking. Ask: are you on the app? Look them up by
 * phone or Patient ID; if not found, open a record and an SMS invites them.
 */
function WalkIn({ type, onClose, onOpen }: { type: 'lab' | 'radiology'; onClose: () => void; onOpen: (orderId: string) => void }) {
  const store = useStore();
  const [q, setQ] = useState('');
  const [searched, setSearched] = useState(false);
  const [pid, setPid] = useState<string | null>(null);
  const [name, setName] = useState('');
  const [birth, setBirth] = useState('');
  const [gender, setGender] = useState<'male' | 'female'>('male');
  const [tests, setTests] = useState<string[]>([]);
  const p = pid ? store.patient(pid) : undefined;
  const options = type === 'lab' ? LAB_TESTS : RADIOLOGY_TESTS;
  const search = () => { setPid(store.findForDesk(q)?.id ?? null); setSearched(true); };
  return (
    <Modal title="مريض في الفرع" onClose={onClose}>
      <p className="small mute" style={{ margin: 0 }}>اسأل المريض: مسجل على التطبيق؟ دوّر برقم موبايله أو رقمه الطبي.</p>
      <form className="row" onSubmit={(e) => { e.preventDefault(); search(); }}>
        <input dir="ltr" style={{ flex: 1 }} value={q} onChange={(e) => setQ(e.target.value)} placeholder="01000000001 أو EG-XXXX-XXXX" aria-label="رقم الموبايل أو الرقم الطبي" />
        <button className="btn">بحث</button>
      </form>
      {p && (
        <div className={`alert ${store.hasApp(p) ? 'good' : 'warn'}`}>
          <b>{p.name}</b> · <span className="code">{p.code}</span> · {store.age(p)} سنة
          <div className="small">{store.hasApp(p) ? 'مسجل على التطبيق: النتيجة هتوصله على التطبيق فوراً.' : 'له ملف ولسه ما دخلش التطبيق: هيلاقي النتيجة أول ما يدخل برقم موبايله.'}</div>
        </div>
      )}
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
          <p className="small mute" style={{ margin: 0 }}>هيوصله SMS فيه رقمه الطبي ورابط التطبيق.</p>
          <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => guarded(() => setPid(store.registerWalkIn({ phone: q, name, birth, gender }).id), 'اتفتح الملف واتبعتت رسالة للمريض')}>افتح الملف وابعت SMS</button>
        </div>
      )}
      {p && (
        <>
          <b>{type === 'lab' ? 'التحاليل المطلوبة' : 'الفحص المطلوب'}</b>
          <div className="row">
            {options.map((t) => (
              <button key={t} className={`btn sm ${tests.includes(t) ? 'primary' : ''}`} onClick={() => setTests(tests.includes(t) ? tests.filter((x) => x !== t) : [...tests, t])}>{t}</button>
            ))}
          </div>
          <button className="btn primary" disabled={!tests.length} onClick={() => { let id = ''; if (guarded(() => { id = store.walkInOrder(p.id, tests).id; })) onOpen(id); }}>افتح الطلب وابدأ</button>
        </>
      )}
      {store.state.sms.length > 0 && (
        <div className="small mute">آخر رسالة (محاكاة): {store.state.sms[0].text}</div>
      )}
    </Modal>
  );
}

const TURNAROUNDS = ['خلال ساعتين', 'نفس اليوم', '24 ساعة', '48 ساعة', '3 أيام', 'أسبوع'];
const PREP: (t: string) => string = (t) =>
  t.includes('سونار') ? 'صيام 6 ساعات ومثانة ممتلئة' : t.includes('مقطعية') || t.includes('رنين') ? 'إحضار الأشعات السابقة' : 'لا يوجد';

/** The lab or center edits its own prices here; patients see them before booking. */
function PriceTable({ type, facilityId }: { type: 'lab' | 'radiology'; facilityId: string }) {
  const store = useStore();
  const tests = type === 'lab' ? LAB_TESTS : RADIOLOGY_TESTS;
  const [draft, setDraft] = useState<Record<string, { price: string; turnaround: string }>>({});
  const current = (t: string) => store.priceOf(facilityId, t);
  const value = (t: string) => draft[t] ?? { price: String(current(t).price), turnaround: current(t).turnaround };
  const changed = Object.entries(draft).filter(([t, v]) => Number(v.price) !== current(t).price || v.turnaround !== current(t).turnaround);
  const save = () => {
    const changes = Object.fromEntries(changed.map(([t, v]) => [t, { price: Number(v.price), turnaround: v.turnaround }]));
    if (guarded(() => store.setPrices(facilityId, changes), `اتحفظت ${changed.length} ${changed.length === 1 ? 'سعر' : 'أسعار'} وظهرت للمرضى`)) setDraft({});
  };
  return (
    <>
      <h1>{type === 'lab' ? 'التحاليل والأسعار' : 'الأشعة والأسعار'}</h1>
      <p className="mute" style={{ margin: 0 }}>عدّل السعر أو مدة النتيجة في الجدول، واضغط «حفظ الأسعار». الأسعار بتظهر للمريض قبل الحجز، والدفع في المكان، ولا تحصيل داخل المنصة.</p>
      <div className="card flat scroll">
        <table>
          <thead><tr><th>الاسم</th><th>السعر (ج.م)</th><th>{type === 'lab' ? 'مدة النتيجة' : 'مدة التقرير'}</th>{type === 'radiology' && <th>التحضير</th>}</tr></thead>
          <tbody>
            {tests.map((t) => {
              const v = value(t);
              const dirty = Number(v.price) !== current(t).price || v.turnaround !== current(t).turnaround;
              return (
                <tr key={t} style={dirty ? { background: 'var(--warn-bg, #FFF4D6)' } : undefined}>
                  <td>{t}</td>
                  <td>
                    <input type="number" min={0} step={5} dir="ltr" value={v.price} aria-label={`سعر ${t}`} style={{ maxWidth: 120 }}
                      onChange={(e) => setDraft({ ...draft, [t]: { ...v, price: e.target.value } })} />
                  </td>
                  <td>
                    <select value={v.turnaround} aria-label={`مدة ${t}`} style={{ maxWidth: 150 }} onChange={(e) => setDraft({ ...draft, [t]: { ...v, turnaround: e.target.value } })}>
                      {[...new Set([v.turnaround, ...TURNAROUNDS])].map((x) => <option key={x}>{x}</option>)}
                    </select>
                  </td>
                  {type === 'radiology' && <td className="small">{PREP(t)}</td>}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      <div className="row">
        <button className="btn primary" disabled={!changed.length} onClick={save}>حفظ الأسعار{changed.length ? ` (${changed.length})` : ''}</button>
        {changed.length > 0 && <button className="btn" onClick={() => setDraft({})}>تراجع</button>}
        {!changed.length && <span className="small mute">غيّر أي سعر في الجدول وبعدين احفظ.</span>}
      </div>
    </>
  );
}
