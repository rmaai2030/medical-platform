import { useEffect, useState, type ReactNode } from 'react';
import { adminPages } from './admin';
import { doctorPages } from './doctor';
import { assistantPages } from './assistant';
import { centerPages } from './lab';
import { patientPages } from './patient';
import { pharmacyPages } from './pharmacy';
import type { Store } from './store';
import type { Role } from './types';
import { ROLE_LABEL } from './types';
import { Modal, Toasts, toast, useStore } from './ui';

export interface Page {
  id: string;
  label: string;
  icon: IconName;
  render: () => ReactNode;
  badge?: (s: Store) => number;
}

/** The patient's mobile app, published separately (Flutter). */
const PATIENT_APP_URL = 'https://claude.ai/artifact/37yiJaq2ZWtJAaTgMf4Ygm';

function pagesFor(role: Role): Page[] {
  switch (role) {
    case 'patient': return patientPages();
    case 'doctor': return doctorPages();
    case 'assistant': return assistantPages();
    case 'pharmacy': return pharmacyPages();
    case 'lab': return centerPages('lab');
    case 'radiology': return centerPages('radiology');
    case 'admin': return adminPages();
  }
}

export default function App() {
  const store = useStore();
  return (
    <>
      {store.current ? <Shell /> : <Login />}
      <Toasts />
    </>
  );
}

// ------------------------------------------------------------------ login

const ROLE_INFO: Record<Role, { icon: IconName; text: string }> = {
  patient: { icon: 'phone', text: 'تجربة الحجز كمريض على نفس البيانات: المواعيد المتاحة والمحجوزة وأقرب موعد' },
  doctor: { icon: 'steth', text: 'مواعيد اليوم، الكشف، الروشتة الذكية، طلب التحاليل والأشعة' },
  assistant: { icon: 'calendar', text: 'استقبال العيادة: الحجز بالتليفون، تسجيل الوصول، نداء الدور، تنظيم المواعيد. بدون اطلاع على الملف الطبي' },
  pharmacy: { icon: 'rx', text: 'فتح الروشتة بالرقم أو الـ QR، الصرف الكامل أو الجزئي، البدائل، المخزون' },
  lab: { icon: 'flask', text: 'استلام الطلبات، مراحل العينة، قراءة صورة النتيجة بالذكاء الاصطناعي' },
  radiology: { icon: 'scan', text: 'استلام الطلبات، المواعيد، التقرير وإرفاق الصور' },
  admin: { icon: 'shield', text: 'مراجعة التراخيص، الاشتراكات، قاعدة الأدوية، الشكاوى، سجل التدقيق' },
};

function Login() {
  const store = useStore();
  return (
    <div className="login">
      <div className="demo-band" style={{ borderRadius: 10 }}>نسخة تجريبية: كل الأشخاص والبيانات وهمية</div>
      <div className="hero">
        <div className="stack">
          <h1>لوحة مقدمي الخدمة الطبية</h1>
          <p style={{ fontSize: 18, margin: 0 }}>
            الطبيب والصيدلية والمعمل ومركز الأشعة على ملف طبي واحد للمريض. ادخل بأي حساب جاهز، وبدّل بينهم من أعلى الشاشة لتجرب الدورة كاملة.
          </p>
          <p className="mute" style={{ margin: 0 }}>
            في التشغيل الفعلي: الدخول برقم الموبايل ورمز التحقق، ولوحة الإدارة بتحقق ثنائي.
          </p>
        </div>
        <div className="pic" aria-hidden="true">
          <CycleArt />
        </div>
      </div>
      <div className="grid g2">
        {store.state.accounts.map((a) => (
          <button className="acc" key={a.id} onClick={() => store.login(a.id)}>
            <span className="ic"><Icon name={ROLE_INFO[a.role].icon} size={26} /></span>
            <span style={{ flex: 1 }}>
              <b style={{ fontSize: 17 }}>{a.name}</b> <span className="chip info">{a.role === 'patient' ? 'مريض (تجربة الحجز)' : ROLE_LABEL[a.role]}</span>
              <div className="small mute">{ROLE_INFO[a.role].text}</div>
            </span>
          </button>
        ))}
        <a className="acc" href={PATIENT_APP_URL} target="_blank" rel="noopener" style={{ textDecoration: 'none', color: 'inherit' }}>
          <span className="ic"><Icon name="phone" size={26} /></span>
          <span style={{ flex: 1 }}>
            <b style={{ fontSize: 17 }}>تطبيق المريض</b> <span className="chip info">موبايل</span>
            <div className="small mute">يفتح في صفحة منفصلة. بياناته التجريبية منفصلة عن هذه اللوحة حتى يعمل الخادم.</div>
          </span>
        </a>
      </div>
    </div>
  );
}

function CycleArt() {
  // Four steps around one record; each label sits outside its dot, never across the centre.
  const steps = [
    { t: 'المريض يحجز', x: 210, y: 46, lx: 210, ly: 30 },
    { t: 'الطبيب يكتب الروشتة', x: 304, y: 140, lx: 304, ly: 176 },
    { t: 'الصيدلية تصرف', x: 210, y: 234, lx: 210, ly: 266 },
    { t: 'المعمل يرسل النتيجة', x: 116, y: 140, lx: 116, ly: 176 },
  ];
  return (
    <svg viewBox="0 0 420 280" width="100%" role="img" aria-label="دورة المريض والطبيب والصيدلية والمعمل حول ملف طبي واحد" style={{ direction: 'ltr' }}>
      <circle cx="210" cy="140" r="94" fill="none" stroke="rgba(255,255,255,.4)" strokeWidth="2" strokeDasharray="6 6" />
      <circle cx="210" cy="140" r="42" fill="rgba(255,255,255,.16)" />
      <text x="210" y="136" textAnchor="middle" fill="#fff" fontSize="15" fontWeight="700">ملف طبي</text>
      <text x="210" y="156" textAnchor="middle" fill="#fff" fontSize="15" fontWeight="700">واحد</text>
      {steps.map((s) => (
        <g key={s.t}>
          <circle cx={s.x} cy={s.y} r="10" fill="#fff" />
          <text x={s.lx} y={s.ly} textAnchor="middle" fill="#fff" fontSize="15">{s.t}</text>
        </g>
      ))}
    </svg>
  );
}

// ------------------------------------------------------------------ shell

function Shell() {
  const store = useStore();
  const acc = store.current!;
  const pages = pagesFor(acc.role);
  const [pageId, setPageId] = useState(pages[0].id);
  const [confirmReset, setConfirmReset] = useState(false);
  useEffect(() => setPageId(pages[0].id), [acc.id]); // eslint-disable-line react-hooks/exhaustive-deps
  const page = pages.find((p) => p.id === pageId) ?? pages[0];
  return (
    <>
      <header className="top">
        <Icon name="cross" size={24} />
        <b>منصة الرعاية الصحية</b>
        <div className="who">
          <span>{acc.name} · {ROLE_LABEL[acc.role]}</span>
          <button className="tb" onClick={() => store.logout()}>تبديل الحساب</button>
          <button className="tb" onClick={() => setConfirmReset(true)}>إعادة البيانات</button>
        </div>
      </header>
      <div className="demo-band">نسخة تجريبية: كل البيانات وهمية وتُحفظ في متصفحك فقط</div>
      <div className="shell">
        <nav className="side" aria-label="أقسام اللوحة">
          {pages.map((p) => {
            const n = p.badge?.(store) ?? 0;
            return (
              <button key={p.id} aria-current={p.id === page.id ? 'page' : undefined} onClick={() => setPageId(p.id)}>
                <Icon name={p.icon} size={20} />
                {p.label}
                {n > 0 && <span className="badge">{n}</span>}
              </button>
            );
          })}
        </nav>
        <main key={acc.id + page.id}>{page.render()}</main>
      </div>
      {confirmReset && (
        <Modal title="إعادة البيانات التجريبية" onClose={() => setConfirmReset(false)}>
          <p style={{ margin: 0 }}>هترجع كل البيانات لأولها وتتمسح أي تجارب عملتها. متأكد؟</p>
          <div className="row">
            <button className="btn danger" onClick={() => { store.reset(); setConfirmReset(false); toast('رجعت البيانات التجريبية لأولها'); }}>إعادة البيانات</button>
            <button className="btn" onClick={() => setConfirmReset(false)}>إلغاء</button>
          </div>
        </Modal>
      )}
    </>
  );
}

// ------------------------------------------------------------------ icons

export type IconName = 'calendar' | 'users' | 'rx' | 'flask' | 'chart' | 'list' | 'box' | 'shield' | 'card' | 'msg' | 'log' | 'steth' | 'scan' | 'phone' | 'cross' | 'clock';

const PATHS: Record<IconName, string> = {
  calendar: 'M4 6h16v14H4zM4 10h16M8 3v4M16 3v4',
  users: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM2.5 20c.6-3.4 3.2-5.5 6.5-5.5s5.9 2.1 6.5 5.5M16 4.3a3.5 3.5 0 0 1 0 6.4M18 14.8c1.9.7 3.2 2.5 3.5 5.2',
  rx: 'M6 4h7a4 4 0 0 1 0 8H6zM6 12v8M10 12l9 8M19 12l-6 8',
  flask: 'M9 3h6M10 3v6L4.5 18.5A1.7 1.7 0 0 0 6 21h12a1.7 1.7 0 0 0 1.5-2.5L14 9V3M7 15h10',
  chart: 'M4 20V10M10 20V4M16 20v-7M22 20H2',
  list: 'M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01',
  box: 'M3 7l9-4 9 4-9 4zM3 7v10l9 4 9-4V7M12 11v10',
  shield: 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM8.5 12l2.5 2.5 4.5-5',
  card: 'M3 6h18v12H3zM3 10h18M7 15h4',
  msg: 'M4 5h16v11H9l-5 4z',
  log: 'M6 3h9l4 4v14H6zM14 3v5h5M9 12h7M9 16h7',
  steth: 'M6 3v6a4 4 0 0 0 8 0V3M10 13v3a5 5 0 0 0 10 0v-2M20 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4z',
  scan: 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M8 12h8M12 8v8',
  phone: 'M7 2h10v20H7zM11 18h2',
  cross: 'M9 3h6v6h6v6h-6v6H9v-6H3V9h6z',
  clock: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2',
};

export function Icon({ name, size = 20 }: { name: IconName; size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" style={{ flex: 'none' }}>
      <path d={PATHS[name]} />
    </svg>
  );
}
