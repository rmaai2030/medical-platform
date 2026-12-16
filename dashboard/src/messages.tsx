import { useState } from 'react';
import { Chip, Empty, fmtDayTime, guarded, useStore } from './ui';

/** Patients' messages to a doctor (after a visit) or a pharmacy (about an order). */
export function Inbox({ doctorId, facilityId }: { doctorId?: string; facilityId?: string }) {
  const store = useStore();
  const threads = store.threadsFor({ doctorId, facilityId });
  const [open, setOpen] = useState<string | null>(threads[0]?.id ?? null);
  const [text, setText] = useState('');
  const t = threads.find((x) => x.id === open);
  return (
    <>
      <h1>رسائل المرضى</h1>
      <p className="mute small" style={{ margin: 0 }}>
        {doctorId ? 'المريض يقدر يكتب لك 14 يوماً بعد الكشف. للحالات العاجلة وجّهه للطوارئ أو لكشف.' : 'أسئلة المرضى عن الطلبات والتوافر.'}
      </p>
      {!threads.length ? <Empty>لا توجد رسائل.</Empty> : (
        <div className="grid g2" style={{ alignItems: 'start' }}>
          <div className="card flat">
            {threads.map((x) => {
              const last = x.messages.at(-1);
              return (
                <div key={x.id} className="item" role="button" tabIndex={0} onClick={() => setOpen(x.id)} onKeyDown={(e) => e.key === 'Enter' && setOpen(x.id)}
                  style={{ background: x.id === open ? 'var(--info-bg)' : undefined }}>
                  <span style={{ flex: 1 }}>
                    <b>{store.patient(x.patientId).name}</b>
                    <div className="small mute" style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', maxWidth: 260 }}>{last?.text}</div>
                  </span>
                  {last?.fromPatient && <Chip tone="warn">بدون رد</Chip>}
                </div>
              );
            })}
          </div>
          {t && (
            <div className="card stack">
              <h3>{store.patient(t.patientId).name}</h3>
              {t.messages.map((m, i) => (
                <div key={i} style={{ alignSelf: m.fromPatient ? 'flex-start' : 'flex-end', maxWidth: '85%', background: m.fromPatient ? 'var(--bg)' : 'var(--info-bg)', borderRadius: 12, padding: '8px 12px' }}>
                  <div>{m.text}</div>
                  <div className="small mute">{fmtDayTime(m.at)}</div>
                </div>
              ))}
              <textarea value={text} onChange={(e) => setText(e.target.value)} placeholder="اكتب ردك" aria-label="الرد" style={{ minHeight: 70 }} />
              <button className="btn primary" style={{ alignSelf: 'flex-start' }} onClick={() => { if (guarded(() => store.reply(t.id, text), 'وصل الرد للمريض')) setText(''); }}>إرسال</button>
            </div>
          )}
        </div>
      )}
    </>
  );
}
