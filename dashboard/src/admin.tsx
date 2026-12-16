import { useState } from 'react';
import { AdminAds } from './ads';
import { DRUGS } from './seed';
import type { SubStatus } from './types';
import type { Page } from './App';
import { Bars, Chip, Empty, Kpi, Modal, fmtDate, fmtDayTime, guarded, money, useStore } from './ui';

export function adminPages(): Page[] {
  return [
    { id: 'overview', label: 'نظرة عامة', icon: 'chart', render: () => <Overview /> },
    { id: 'verify', label: 'مراجعة التراخيص', icon: 'shield', render: () => <Verify />, badge: (s) => s.state.applications.filter((a) => a.status === 'pending').length },
    { id: 'subs', label: 'الاشتراكات والباقات', icon: 'card', render: () => <Subscriptions /> },
    { id: 'drugs', label: 'قاعدة الأدوية', icon: 'rx', render: () => <Drugs /> },
    { id: 'ads', label: 'الإعلانات', icon: 'msg', render: () => <AdminAds />, badge: (s) => s.state.ads.filter((a) => a.status === 'pending').length },
    { id: 'complaints', label: 'الشكاوى', icon: 'msg', render: () => <Complaints />, badge: (s) => s.state.complaints.filter((c) => c.status === 'open').length },
    { id: 'audit', label: 'سجل التدقيق', icon: 'log', render: () => <Audit /> },
  ];
}

const KIND_LABEL = { doctor: 'طبيب', clinic: 'عيادة', pharmacy: 'صيدلية', lab: 'معمل تحاليل', radiology: 'مركز أشعة' } as const;
const SUB_LABEL: Record<SubStatus, string> = { trial: 'فترة تجربة', active: 'نشط', overdue: 'متأخر', cancelled: 'ملغي' };
const SUB_TONE = { trial: 'info', active: 'good', overdue: 'bad', cancelled: 'neutral' } as const;

function Overview() {
  const s = useStore().state;
  const active = s.subscriptions.filter((x) => x.status === 'active');
  const plan = (id: string) => s.plans.find((p) => p.id === id)!;
  const mrr = active.reduce((sum, x) => sum + plan(x.planId).monthly, 0);
  const byGov: Record<string, number> = {};
  for (const p of s.patients) byGov[p.governorate] = (byGov[p.governorate] ?? 0) + 1;
  for (const d of s.doctors) byGov[d.governorate] = (byGov[d.governorate] ?? 0) + 1;
  for (const f of s.facilities) byGov[f.governorate] = (byGov[f.governorate] ?? 0) + 1;
  return (
    <>
      <h1>نظرة عامة على المنصة</h1>
      <p className="mute" style={{ margin: 0 }}>كل الأرقام هنا من البيانات التجريبية.</p>
      <div className="kpis">
        <Kpi value={s.patients.length} label="مرضى مسجلون" />
        <Kpi value={s.doctors.length} label="أطباء" />
        <Kpi value={s.facilities.filter((f) => f.type === 'pharmacy').length} label="صيدليات" />
        <Kpi value={s.facilities.filter((f) => f.type !== 'pharmacy').length} label="معامل ومراكز أشعة" />
        <Kpi value={s.appointments.length} label="حجوزات" />
        <Kpi value={s.prescriptions.length} label="روشتات" />
        <Kpi value={money(mrr)} label="إيراد شهري متوقع (اشتراكات نشطة)" />
      </div>
      <div className="grid g2">
        <div className="card stack"><h3>التوزيع الجغرافي (مستخدمون ومنشآت)</h3><Bars rows={Object.entries(byGov).map(([label, value]) => ({ label, value })).sort((a, b) => b.value - a.value)} /></div>
        <div className="card stack">
          <h3>الاشتراكات حسب الحالة</h3>
          <Bars rows={(Object.keys(SUB_LABEL) as SubStatus[]).map((k) => ({ label: SUB_LABEL[k], value: s.subscriptions.filter((x) => x.status === k).length })).filter((r) => r.value)} />
        </div>
      </div>
    </>
  );
}

function Verify() {
  const store = useStore();
  const apps = store.state.applications;
  const [rejecting, setRejecting] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const pending = apps.filter((a) => a.status === 'pending');
  const done = apps.filter((a) => a.status !== 'pending').sort((a, b) => (b.decidedAt ?? 0) - (a.decidedAt ?? 0));
  return (
    <>
      <h1>مراجعة التراخيص</h1>
      <p className="mute" style={{ margin: 0 }}>لا يُفعَّل حساب طبيب أو منشأة قبل مراجعة الهوية والترخيص. القبول يبدأ فترة تجربة مجانية.</p>
      {!pending.length && <Empty>لا توجد طلبات تنتظر المراجعة.</Empty>}
      <div className="grid g2">
        {pending.map((a) => (
          <div className="card stack" key={a.id}>
            <div className="spread"><h3>{a.name}</h3><Chip tone="info">{KIND_LABEL[a.kind]}</Chip></div>
            <div className="small">{a.detail} · {a.city}، {a.governorate}</div>
            <div className="small">رقم القيد / الترخيص: <b>{a.licenseNo}</b></div>
            <div className="row" style={{ gap: 6 }}>{a.documents.map((d) => <Chip key={d}>{d}</Chip>)}</div>
            <div className="small mute">قُدّم {fmtDayTime(a.submittedAt)}</div>
            <div className="row">
              <button className="btn primary" onClick={() => guarded(() => store.decideApplication(a.id, true), `تم قبول ${a.name} وبدأت فترة التجربة`)}>قبول وتفعيل</button>
              <button className="btn danger" onClick={() => { setRejecting(a.id); setReason(''); }}>رفض</button>
            </div>
          </div>
        ))}
      </div>
      {done.length > 0 && (
        <div className="card flat scroll">
          <h2 style={{ padding: '14px 16px' }}>تم البت فيها</h2>
          <table>
            <thead><tr><th>الاسم</th><th>النوع</th><th>القرار</th><th>السبب</th><th>التاريخ</th></tr></thead>
            <tbody>
              {done.map((a) => (
                <tr key={a.id}>
                  <td>{a.name}</td>
                  <td>{KIND_LABEL[a.kind]}</td>
                  <td><Chip tone={a.status === 'approved' ? 'good' : 'bad'}>{a.status === 'approved' ? 'مقبول' : 'مرفوض'}</Chip></td>
                  <td>{a.reason ?? '—'}</td>
                  <td>{a.decidedAt ? fmtDate(a.decidedAt) : ''}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {rejecting && (
        <Modal title="سبب الرفض" onClose={() => setRejecting(null)}>
          <label className="f">يصل السبب لمقدم الطلب<textarea value={reason} onChange={(e) => setReason(e.target.value)} autoFocus /></label>
          <button className="btn danger" onClick={() => { if (guarded(() => store.decideApplication(rejecting, false, reason), 'تم رفض الطلب')) setRejecting(null); }}>تأكيد الرفض</button>
        </Modal>
      )}
    </>
  );
}

function Subscriptions() {
  const store = useStore();
  const s = store.state;
  return (
    <>
      <h1>الاشتراكات والباقات</h1>
      <div className="alert info">المريض مجاني. لا مدفوعات ولا عمولات داخل المنصة: الإدارة تسجّل الدفعة يدوياً بعد تحصيلها خارج المنصة.</div>
      <div className="card flat scroll">
        <h2 style={{ padding: '14px 16px' }}>الباقات (أسعار مقترحة للاختبار)</h2>
        <table>
          <thead><tr><th>الباقة</th><th>شهري</th><th>سنوي</th><th>فترة التجربة</th></tr></thead>
          <tbody>{s.plans.map((p) => <tr key={p.id}><td><b>{p.name}</b></td><td>{money(p.monthly)}</td><td>{money(p.yearly)}</td><td>{p.trialDays} يوم</td></tr>)}</tbody>
        </table>
      </div>
      <div className="card flat scroll">
        <h2 style={{ padding: '14px 16px' }}>المشتركون</h2>
        <table>
          <thead><tr><th>المشترك</th><th>النوع</th><th>الحالة</th><th>التجديد</th><th></th></tr></thead>
          <tbody>
            {s.subscriptions.map((x) => (
              <tr key={x.id}>
                <td><b>{x.subscriber}</b></td>
                <td>{KIND_LABEL[x.kind]}</td>
                <td><Chip tone={SUB_TONE[x.status]}>{SUB_LABEL[x.status]}</Chip></td>
                <td>{fmtDate(x.renewsAt)}</td>
                <td className="row" style={{ gap: 6 }}>
                  <button className="btn sm" onClick={() => store.setSubscription(x.id, 'active')}>تسجيل دفعة شهر</button>
                  {x.status !== 'cancelled' && <button className="btn sm danger" onClick={() => store.setSubscription(x.id, 'cancelled')}>إيقاف</button>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function Drugs() {
  const s = useStore().state;
  const manual = s.prescriptions.flatMap((r) => r.items.filter((i) => i.manual).map((i) => ({ i, r })));
  return (
    <>
      <h1>قاعدة الأدوية</h1>
      <div className="alert warn">القائمة الحالية عينة تجريبية. القرار المعلّق: ترخيص قاعدة أدوية مصرية تجارية، أو بناؤها من قوائم هيئة الدواء مع مراجعة صيدلي.</div>
      <div className="card flat scroll">
        <h2 style={{ padding: '14px 16px' }}>أدوية كتبها الأطباء يدوياً وتحتاج مراجعة ({manual.length})</h2>
        {!manual.length ? <p className="mute" style={{ padding: 16 }}>لا يوجد.</p> : (
          <table>
            <thead><tr><th>الاسم كما كُتب</th><th>المادة الفعالة</th><th>الطبيب</th><th>التاريخ</th></tr></thead>
            <tbody>{manual.map(({ i, r }, k) => <tr key={k}><td>{i.name}</td><td>{i.ingredient || '—'}</td><td>{s.doctors.find((d) => d.id === r.doctorId)?.name}</td><td>{fmtDate(r.issuedAt)}</td></tr>)}</tbody>
          </table>
        )}
      </div>
      <div className="card flat scroll">
        <h2 style={{ padding: '14px 16px' }}>الأدوية ({DRUGS.length})</h2>
        <table>
          <thead><tr><th>الاسم التجاري</th><th>المادة الفعالة</th><th>التركيز</th><th>الشكل</th><th></th></tr></thead>
          <tbody>{DRUGS.map((d) => <tr key={d.id}><td className="ltr"><b>{d.trade}</b></td><td className="ltr">{d.ingredient}</td><td className="ltr">{d.strength}</td><td>{d.form}</td><td>{d.controlled && <Chip tone="bad">جدول مخدرات</Chip>}</td></tr>)}</tbody>
        </table>
      </div>
    </>
  );
}

function Complaints() {
  const store = useStore();
  const list = store.state.complaints;
  return (
    <>
      <h1>الشكاوى</h1>
      {!list.length && <Empty>لا توجد شكاوى.</Empty>}
      {list.map((c) => (
        <div className="card stack" key={c.id}>
          <div className="spread">
            <b>{c.from} ← {c.about}</b>
            <select value={c.status} onChange={(e) => store.setComplaint(c.id, e.target.value as 'open')} style={{ width: 160 }} aria-label="حالة الشكوى">
              <option value="open">جديدة</option>
              <option value="in_progress">قيد المتابعة</option>
              <option value="closed">مغلقة</option>
            </select>
          </div>
          <p style={{ margin: 0 }}>{c.text}</p>
          <span className="small mute">{fmtDayTime(c.at)}</span>
        </div>
      ))}
    </>
  );
}

function Audit() {
  const store = useStore();
  const list = store.state.audit;
  return (
    <>
      <h1>سجل التدقيق</h1>
      <p className="mute" style={{ margin: 0 }}>كل اطلاع على ملف مريض وكل تعديل يُسجَّل، ولا يمكن تعديل السجل أو حذفه على الخادم.</p>
      <div className="card flat scroll">
        <table>
          <thead><tr><th>الوقت</th><th>من</th><th>الإجراء</th><th>المريض</th></tr></thead>
          <tbody>
            {list.slice(0, 200).map((a, i) => (
              <tr key={i}>
                <td className="small">{fmtDayTime(a.at)}</td>
                <td>{a.actor}</td>
                <td>{a.action}</td>
                <td>{a.patientId ? store.patient(a.patientId)?.name : '—'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
