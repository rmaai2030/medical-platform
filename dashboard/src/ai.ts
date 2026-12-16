import type { ResultRow } from './types';

type SampleFn = ((input: string, opts?: Record<string, unknown>) => Promise<{ text: string }>) & {
  json: <T>(input: string, opts?: Record<string, unknown>) => Promise<T>;
  limits: () => Promise<{ images?: { maxCount: number; maxInputBytes: number; mediaTypes: string[] } }>;
};

declare global {
  interface Window {
    claude?: { use: (name: string) => Promise<unknown> };
  }
}

let samplePromise: Promise<SampleFn | null> | null = null;

/** The page's access to Claude, or null where this view cannot use it. */
export function getSample(): Promise<SampleFn | null> {
  if (!samplePromise) {
    samplePromise = (async () => {
      try {
        const s = (await window.claude?.use('sample')) as SampleFn | null | undefined;
        if (!s) return null;
        const lim = await s.limits().catch(() => null);
        return lim?.images ? s : null;
      } catch {
        return null;
      }
    })();
  }
  return samplePromise;
}

export interface Extraction {
  patient_name: string | null;
  report_date: string | null;
  rows: ResultRow[];
  warnings: string[];
}

const ERRORS: Record<string, string> = {
  not_granted: 'لم يتم السماح للصفحة باستخدام Claude. اسمح من النافذة التي ظهرت وجرّب مرة أخرى.',
  rate_limited: 'طلبات كثيرة. انتظر قليلاً ثم جرّب.',
  image_rejected: 'الصورة غير مقبولة. استخدم صورة JPG أو PNG أوضح.',
  invalid_json: 'لم نستطع قراءة القيم من الصورة. جرّب صورة أوضح أو أدخل القيم يدوياً.',
  refused: 'لم تتم قراءة هذه الصورة. أدخل القيم يدوياً.',
};

export function aiErrorText(e: unknown): string {
  const code = (e as { code?: string })?.code;
  return (code && ERRORS[code]) || 'تعذّرت القراءة الآن. جرّب مرة أخرى أو أدخل القيم يدوياً.';
}

/**
 * Reads a photographed or scanned lab report into rows for a person to review.
 * Claude only transcribes: it is told not to interpret, diagnose or guess missing values.
 */
export async function extractLabValues(image: Blob, expected: { tests: string[] }, signal?: AbortSignal): Promise<Extraction> {
  const sample = await getSample();
  if (!sample) throw { code: 'unavailable' };
  const prompt = [
    'The image is a medical laboratory report (it may be in English, Arabic, or both).',
    'Transcribe every result row exactly as printed. Do NOT interpret, diagnose, add advice, or invent values.',
    'If a value or range is unreadable, use an empty string for it and add a warning.',
    `The lab expects these tests (for context only, transcribe whatever is printed): ${expected.tests.join(', ')}.`,
    'For "flag": compare the value with the printed reference range: "high", "low", "normal", or "unknown" when there is no numeric range.',
    'Reply with only JSON of this shape:',
    '{"patient_name": string|null, "report_date": string|null, "rows": [{"test": string, "value": string, "unit": string, "range": string, "flag": "high"|"low"|"normal"|"unknown"}], "warnings": [string]}',
    'Write warnings in Arabic. Keep test names, units and values exactly as printed.',
  ].join('\n');
  const out = await sample.json<Extraction>(prompt, { images: [image], signal, cache: false });
  const rows = Array.isArray(out?.rows) ? out.rows : [];
  return {
    patient_name: typeof out?.patient_name === 'string' ? out.patient_name : null,
    report_date: typeof out?.report_date === 'string' ? out.report_date : null,
    rows: rows.map((r) => ({
      test: String(r?.test ?? ''),
      value: String(r?.value ?? ''),
      unit: String(r?.unit ?? ''),
      range: String(r?.range ?? ''),
      flag: (['high', 'low', 'normal'] as const).includes(r?.flag as 'high') ? (r.flag as ResultRow['flag']) : 'unknown',
    })),
    warnings: Array.isArray(out?.warnings) ? out.warnings.map(String) : [],
  };
}

/** Loose name check: do most words of the order's patient name appear on the report? */
export function namesMatch(onReport: string | null, expected: string): boolean | null {
  if (!onReport) return null;
  const clean = (s: string) => s.replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').trim();
  const a = clean(onReport);
  const words = clean(expected).split(/\s+/).filter((w) => w.length > 1);
  const hits = words.filter((w) => a.includes(w)).length;
  return hits >= Math.min(2, words.length);
}

// ------------------------------------------------------------------------
// An invented report image, so the AI reading can be tried without real data.

const SAMPLE_VALUES: Record<string, [string, string, string, string][]> = {
  'صورة دم كاملة CBC': [
    ['Hemoglobin', '11.2', 'g/dL', '12.0 - 16.0'],
    ['RBC', '4.3', 'x10^6/uL', '4.2 - 5.4'],
    ['WBC', '12.8', 'x10^3/uL', '4.0 - 11.0'],
    ['Platelets', '260', 'x10^3/uL', '150 - 400'],
  ],
  'تحليل بول كامل': [
    ['Pus cells', '8 - 10', '/HPF', '0 - 5'],
    ['RBCs', '1 - 2', '/HPF', '0 - 3'],
    ['Protein', 'Nil', '', 'Nil'],
  ],
  'سكر صائم': [['Fasting blood glucose', '148', 'mg/dL', '70 - 100']],
  'سكر تراكمي HbA1c': [['HbA1c', '8.1', '%', '4.0 - 5.6']],
  'وظائف كلى': [
    ['Creatinine', '1.1', 'mg/dL', '0.7 - 1.3'],
    ['Urea', '34', 'mg/dL', '15 - 45'],
  ],
  'وظائف كبد': [
    ['ALT (SGPT)', '41', 'U/L', '7 - 56'],
    ['AST (SGOT)', '38', 'U/L', '10 - 40'],
  ],
  'دهون ثلاثية وكوليسترول': [
    ['Total cholesterol', '232', 'mg/dL', '< 200'],
    ['Triglycerides', '180', 'mg/dL', '< 150'],
  ],
  'هرمون الغدة الدرقية TSH': [['TSH', '2.4', 'mIU/L', '0.4 - 4.0']],
  'فيتامين د': [['Vitamin D (25-OH)', '14', 'ng/mL', '30 - 100']],
};

export async function makeSampleReport(patientName: string, labName: string, tests: string[]): Promise<Blob> {
  const rows = tests.flatMap((t) => SAMPLE_VALUES[t] ?? []);
  const W = 1000;
  const H = 360 + rows.length * 46;
  const c = document.createElement('canvas');
  c.width = W;
  c.height = H;
  const g = c.getContext('2d')!;
  try {
    await document.fonts.ready;
  } catch {
    /* fonts optional */
  }
  const font = (size: number, bold = false) => `${bold ? '700 ' : ''}${size}px 'Cairo Variable', Cairo, Arial, sans-serif`;
  g.fillStyle = '#fff';
  g.fillRect(0, 0, W, H);
  g.fillStyle = '#0e7c86';
  g.fillRect(0, 0, W, 96);
  g.fillStyle = '#fff';
  g.direction = 'rtl';
  g.textAlign = 'right';
  g.font = font(34, true);
  g.fillText(labName, W - 40, 60);
  g.direction = 'ltr';
  g.textAlign = 'left';
  g.font = font(20);
  g.fillText('LABORATORY REPORT', 40, 58);

  g.fillStyle = '#13201f';
  g.direction = 'rtl';
  g.textAlign = 'right';
  g.font = font(24, true);
  g.fillText(`اسم المريض: ${patientName}`, W - 40, 150);
  g.font = font(20);
  const d = new Date();
  g.fillText(`التاريخ: ${d.getDate()}/${d.getMonth() + 1}/${d.getFullYear()}`, W - 40, 190);
  g.fillStyle = '#9b2c20';
  g.fillText('تقرير تجريبي – كل البيانات وهمية', 360, 190);

  g.direction = 'ltr';
  g.textAlign = 'left';
  const cols = [40, 380, 560, 720];
  const head = ['Test', 'Result', 'Unit', 'Reference range'];
  g.fillStyle = '#eef3f3';
  g.fillRect(30, 225, W - 60, 44);
  g.fillStyle = '#13201f';
  g.font = font(20, true);
  head.forEach((h, i) => g.fillText(h, cols[i], 255));
  g.font = font(21);
  rows.forEach((r, k) => {
    const y = 305 + k * 46;
    r.forEach((v, i) => g.fillText(v, cols[i], y));
    g.strokeStyle = '#dfe7e7';
    g.beginPath();
    g.moveTo(30, y + 16);
    g.lineTo(W - 30, y + 16);
    g.stroke();
  });
  g.fillStyle = '#5b6b6c';
  g.font = font(16);
  g.fillText('Results must be interpreted by the treating physician.', 40, H - 24);
  return await new Promise<Blob>((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('canvas'))), 'image/png'));
}
