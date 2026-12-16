import { createContext, useContext, useEffect, useState, useSyncExternalStore, type ReactNode } from 'react';
import { RuleError, Store } from './store';
import type { OrderStatus, RxStatus } from './types';
import { ORDER_STATUS, RX_STATUS } from './types';

export const StoreCtx = createContext<Store>(null!);

/** The store, re-rendering the component whenever the data changes. */
export function useStore(): Store {
  const store = useContext(StoreCtx);
  useSyncExternalStore(store.subscribe, store.getVersion);
  return store;
}

// ------------------------------------------------------------------ dates

const WEEKDAYS = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const MONTHS = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

export function fmtTime(ts: number) {
  const d = new Date(ts);
  const h = d.getHours() % 12 || 12;
  return `${h}:${String(d.getMinutes()).padStart(2, '0')} ${d.getHours() < 12 ? 'ص' : 'م'}`;
}

export function fmtDay(ts: number) {
  const d = new Date(ts);
  const n = new Date();
  const diff = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() - new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime()) / 86_400_000);
  if (diff === 0) return 'اليوم';
  if (diff === 1) return 'بكرة';
  if (diff === -1) return 'امبارح';
  return `${WEEKDAYS[d.getDay()]} ${d.getDate()} ${MONTHS[d.getMonth()]}`;
}

export const fmtDate = (ts: number) => {
  const d = new Date(ts);
  return `${d.getDate()} ${MONTHS[d.getMonth()]} ${d.getFullYear()}`;
};
export const fmtDayTime = (ts: number) => `${fmtDay(ts)} · ${fmtTime(ts)}`;
export const money = (n: number) => `${n.toLocaleString('en-US')} ج.م`;

// ------------------------------------------------------------ components

export type Tone = 'good' | 'warn' | 'bad' | 'info' | 'neutral';

export function Chip({ tone = 'neutral', children }: { tone?: Tone; children: ReactNode }) {
  return <span className={`chip ${tone === 'neutral' ? '' : tone}`}>{children}</span>;
}

export const rxTone = (s: RxStatus): Tone =>
  s === 'dispensed' ? 'good' : s === 'partial' ? 'warn' : s === 'cancelled' ? 'bad' : s === 'expired' ? 'neutral' : 'info';
export const RxChip = ({ s }: { s: RxStatus }) => <Chip tone={rxTone(s)}>{RX_STATUS[s]}</Chip>;

export const orderTone = (s: OrderStatus): Tone => (s === 'ready' ? 'good' : s === 'cancelled' ? 'bad' : s === 'fresh' ? 'info' : 'warn');
export const OrderChip = ({ s }: { s: OrderStatus }) => <Chip tone={orderTone(s)}>{ORDER_STATUS[s]}</Chip>;

export function Kpi({ value, label }: { value: ReactNode; label: string }) {
  return (
    <div className="kpi">
      <div className="v">{value}</div>
      <div className="l">{label}</div>
    </div>
  );
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="card mute" style={{ textAlign: 'center' }}>{children}</div>;
}

export function Bars({ rows }: { rows: { label: string; value: number }[] }) {
  const max = Math.max(1, ...rows.map((r) => r.value));
  if (!rows.length) return <p className="mute">لا توجد بيانات بعد.</p>;
  return (
    <div className="stack">
      {rows.map((r) => (
        <div className="bar" key={r.label}>
          <span>{r.label}</span>
          <b>{r.value}</b>
          <div className="track">
            <div className="fill" style={{ width: `${(r.value / max) * 100}%` }} />
          </div>
        </div>
      ))}
    </div>
  );
}

export function Modal({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  useEffect(() => {
    const k = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, [onClose]);
  return (
    <div className="backdrop" onClick={onClose}>
      <div className="modal" role="dialog" aria-modal="true" aria-label={title} onClick={(e) => e.stopPropagation()}>
        <div className="spread">
          <h2>{title}</h2>
          <button className="btn sm" onClick={onClose} aria-label="إغلاق">✕</button>
        </div>
        {children}
      </div>
    </div>
  );
}

// --------------------------------------------------------------- toasts

let pushToast: (text: string, bad?: boolean) => void = () => {};
export const toast = (text: string, bad = false) => pushToast(text, bad);

export function Toasts() {
  const [t, setT] = useState<{ text: string; bad: boolean } | null>(null);
  useEffect(() => {
    let timer: ReturnType<typeof setTimeout>;
    pushToast = (text, bad = false) => {
      setT({ text, bad });
      clearTimeout(timer);
      timer = setTimeout(() => setT(null), 3800);
    };
    return () => clearTimeout(timer);
  }, []);
  return t ? <div className={`toast ${t.bad ? 'bad' : ''}`} role="status">{t.text}</div> : null;
}

/** Runs an action and shows a rule's refusal as a message instead of failing. */
export function guarded(action: () => void, success?: string): boolean {
  try {
    action();
    if (success) toast(success);
    return true;
  } catch (e) {
    if (e instanceof RuleError) {
      toast(e.message, true);
      return false;
    }
    throw e;
  }
}

export function Info({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="row" style={{ alignItems: 'flex-start', gap: 6 }}>
      <span className="mute" style={{ minWidth: 110 }}>{label}</span>
      <span style={{ flex: 1 }}>{children}</span>
    </div>
  );
}

/** Thumbnails that open full size, with previous/next between them. */
export function Gallery({ images, label }: { images: string[]; label: string }) {
  const [open, setOpen] = useState<number | null>(null);
  useEffect(() => {
    if (open === null) return;
    const k = (e: KeyboardEvent) => {
      if (e.key === 'ArrowLeft') setOpen((i) => (i === null ? i : Math.min(images.length - 1, i + 1)));
      if (e.key === 'ArrowRight') setOpen((i) => (i === null ? i : Math.max(0, i - 1)));
    };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, [open, images.length]);
  if (!images.length) return null;
  return (
    <>
      <div className="row">
        {images.map((src, i) => (
          <button key={i} className="thumb-btn" onClick={() => setOpen(i)} aria-label={`تكبير ${label} ${i + 1}`}>
            <img src={src} className="thumb" alt={`${label} ${i + 1}`} />
          </button>
        ))}
      </div>
      {open !== null && (
        <div className="backdrop viewer" onClick={() => setOpen(null)}>
          <div className="viewer-box" onClick={(e) => e.stopPropagation()} role="dialog" aria-modal="true" aria-label={label}>
            <div className="spread">
              <b>{label} {open + 1} من {images.length}</b>
              <div className="row">
                <button className="btn sm" disabled={open === 0} onClick={() => setOpen(open - 1)}>السابقة</button>
                <button className="btn sm" disabled={open === images.length - 1} onClick={() => setOpen(open + 1)}>التالية</button>
                <button className="btn sm" onClick={() => setOpen(null)} aria-label="إغلاق">✕</button>
              </div>
            </div>
            <img src={images[open]} alt={`${label} ${open + 1}`} className="viewer-img" />
          </div>
        </div>
      )}
    </>
  );
}

/** Downsizes an image file to a small JPEG data URL for keeping with the result. */
export async function toThumbnail(file: Blob, max = 1100): Promise<string> {
  const bmp = await createImageBitmap(file);
  const scale = Math.min(1, max / Math.max(bmp.width, bmp.height));
  const c = document.createElement('canvas');
  c.width = Math.round(bmp.width * scale);
  c.height = Math.round(bmp.height * scale);
  c.getContext('2d')!.drawImage(bmp, 0, 0, c.width, c.height);
  return c.toDataURL('image/jpeg', 0.72);
}

/** One to five stars; clickable when [onPick] is given. */
export function Stars({ value, onPick }: { value: number; onPick?: (n: number) => void }) {
  return (
    <span aria-label={`${value.toFixed(1)} من 5`} style={{ color: '#C98A00', letterSpacing: 1, whiteSpace: 'nowrap' }}>
      {[1, 2, 3, 4, 5].map((i) =>
        onPick ? (
          <button key={i} type="button" onClick={() => onPick(i)} aria-label={`${i} نجوم`} style={{ background: 'none', border: 0, color: 'inherit', font: 'inherit', cursor: 'pointer', padding: 2 }}>
            {value >= i ? '★' : '☆'}
          </button>
        ) : (
          <span key={i}>{value >= i - 0.25 ? '★' : '☆'}</span>
        ),
      )}
    </span>
  );
}
