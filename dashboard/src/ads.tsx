import { useState } from 'react';
import type { AdStatus } from './types';
import { Chip, Empty, Modal, fmtDate, guarded, useStore } from './ui';

const LABEL: Record<AdStatus, string> = { pending: 'في انتظار المراجعة', approved: 'منشور', rejected: 'مرفوض' };
const TONE = { pending: 'warn', approved: 'good', rejected: 'bad' } as const;

const RULES = [
  'الإعلان بيظهر للمرضى عليه كلمة «إعلان» واضحة، بعد موافقة إدارة المنصة.',
  'ممنوع الإعلان عن أدوية تُصرف بروشتة، أو أي ادعاء علاجي زي «علاج نهائي» أو «شفاء مضمون».',
  'الإعلان بيتوجّه حسب المحافظة بس، ومش بيستخدم أمراض المريض أو ملفه الطبي.',
];

/** A provider writes an offer and follows its review. */
export function ProviderAds() {
  const store = useStore();
  const me = store.current!;
  const mine = store.state.ads.filter((a) => a.owner === me.id);
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  return (
    <>
      <h1>الإعلانات والعروض</h1>
      <div className="card stack">
        <h3>إعلان جديد</h3>
        <input value={title} onChange={(e) => setTitle(e.target.value)} placeholder="العنوان: باقة فحص شامل" aria-label="عنوان الإعلان" />
        <textarea value={body} onChange={(e) => setBody(e.target.value)} placeholder="التفاصيل: المحتوى، المواعيد، المكان" aria-label="نص الإعلان" />
        <ul className="small mute" style={{ margin: 0, paddingInlineStart: 18 }}>{RULES.map((r) => <li key={r}>{r}</li>)}</ul>
        <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => {
          if (guarded(() => store.submitAd(title, body, 'الدقهلية'), 'اتبعت الإعلان للمراجعة')) { setTitle(''); setBody(''); }
        }}>إرسال للمراجعة</button>
      </div>
      <h3>إعلاناتي</h3>
      {!mine.length && <Empty>لا توجد إعلانات.</Empty>}
      {mine.map((a) => (
        <div key={a.id} className="card flat stack" style={{ gap: 4 }}>
          <div className="spread"><b>{a.title}</b><Chip tone={TONE[a.status]}>{LABEL[a.status]}</Chip></div>
          <span className="small">{a.body}</span>
          {a.reason && <div className="alert bad small">سبب الرفض: {a.reason}</div>}
        </div>
      ))}
    </>
  );
}

/** The platform approves or rejects ads before patients see them. */
export function AdminAds() {
  const store = useStore();
  const [rejecting, setRejecting] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const list = [...store.state.ads].sort((a, b) => (a.status === 'pending' ? -1 : 0) - (b.status === 'pending' ? -1 : 0) || b.submittedAt - a.submittedAt);
  return (
    <>
      <h1>مراجعة الإعلانات</h1>
      <div className="alert info small">{RULES.join(' ')}</div>
      {!list.length && <Empty>لا توجد إعلانات.</Empty>}
      {list.map((a) => (
        <div key={a.id} className="card flat stack" style={{ gap: 6 }}>
          <div className="spread"><span><b>{a.title}</b> <span className="small mute">· {a.ownerName} · {fmtDate(a.submittedAt)}</span></span><Chip tone={TONE[a.status]}>{LABEL[a.status]}</Chip></div>
          <span>{a.body}</span>
          {a.reason && <div className="small mute">سبب الرفض: {a.reason}</div>}
          {a.status === 'pending' && (
            <div className="row">
              <button className="btn primary sm" onClick={() => guarded(() => store.reviewAd(a.id, true), 'اتنشر الإعلان')}>موافقة ونشر</button>
              <button className="btn sm danger" onClick={() => { setRejecting(a.id); setReason(''); }}>رفض</button>
            </div>
          )}
        </div>
      ))}
      {rejecting && (
        <Modal title="سبب رفض الإعلان" onClose={() => setRejecting(null)}>
          <textarea value={reason} onChange={(e) => setReason(e.target.value)} placeholder="مثال: فيه ادعاء علاجي" />
          <button className="btn danger" onClick={() => { if (guarded(() => store.reviewAd(rejecting, false, reason), 'اترفض الإعلان')) setRejecting(null); }}>رفض</button>
        </Modal>
      )}
    </>
  );
}
