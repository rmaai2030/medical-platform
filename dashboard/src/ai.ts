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
  return renderReport(patientName, labName, tests.flatMap((t) => SAMPLE_VALUES[t] ?? []), new Date());
}

/** The "original report" image of a seeded result, drawn from its rows (demo only). */
export async function reportFromRows(patientName: string, labName: string, rows: ResultRow[], when: number): Promise<Blob> {
  return renderReport(patientName, labName, rows.map((r) => [r.test, r.value, r.unit, r.range]), new Date(when));
}

async function fontsReady() {
  try {
    await document.fonts.ready;
  } catch {
    /* fonts optional */
  }
}

const font = (size: number, bold = false) => `${bold ? '700 ' : ''}${size}px 'Cairo Variable', Cairo, Arial, sans-serif`;

const toBlob = (c: HTMLCanvasElement, type = 'image/png') =>
  new Promise<Blob>((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('canvas'))), type, 0.85));

async function renderReport(patientName: string, labName: string, rows: string[][], d: Date): Promise<Blob> {
  const W = 1000;
  const H = 360 + rows.length * 46;
  const c = document.createElement('canvas');
  c.width = W;
  c.height = H;
  const g = c.getContext('2d')!;
  await fontsReady();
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
  return toBlob(c);
}

/**
 * An ILLUSTRATIVE scan picture for the demo: a drawn ultrasound-style fan with
 * noise, clearly labelled as not a real medical image.
 */
export async function makeScanPlaceholder(patientName: string, view: string, seed: number, when: number): Promise<Blob> {
  const W = 900;
  const H = 680;
  const c = document.createElement('canvas');
  c.width = W;
  c.height = H;
  const g = c.getContext('2d')!;
  await fontsReady();
  let x = seed || 1;
  const rnd = () => ((x = (x * 16807) % 2147483647) / 2147483647);
  g.fillStyle = '#000';
  g.fillRect(0, 0, W, H);
  const cx = W / 2;
  const top = 70;
  const R = 560;
  const a0 = Math.PI / 2 - 0.62;
  const a1 = Math.PI / 2 + 0.62;
  g.save();
  g.beginPath();
  g.moveTo(cx, top);
  g.arc(cx, top, R, a0, a1);
  g.closePath();
  g.clip();
  const grad = g.createRadialGradient(cx, top, 20, cx, top, R);
  grad.addColorStop(0, '#5a5a5a');
  grad.addColorStop(0.5, '#3a3a3a');
  grad.addColorStop(1, '#151515');
  g.fillStyle = grad;
  g.fillRect(0, 0, W, H);
  for (let i = 0; i < 9000; i++) {
    const v = Math.floor(rnd() * 140);
    g.fillStyle = `rgba(${v},${v},${v},0.55)`;
    g.fillRect(rnd() * W, top + rnd() * R, 2 + rnd() * 3, 1 + rnd() * 2);
  }
  for (let k = 0; k < 2; k++) {
    g.fillStyle = 'rgba(8,8,8,0.75)';
    g.beginPath();
    g.ellipse(cx - 120 + k * 240 + rnd() * 40, 330 + rnd() * 80, 70 + rnd() * 40, 45 + rnd() * 25, rnd(), 0, Math.PI * 2);
    g.fill();
  }
  g.restore();
  g.fillStyle = '#d9d9d9';
  g.font = font(18);
  g.direction = 'ltr';
  g.textAlign = 'left';
  g.fillText(view, 24, 36);
  const d = new Date(when);
  g.fillText(`${d.getDate()}/${d.getMonth() + 1}/${d.getFullYear()}`, 24, 62);
  g.direction = 'rtl';
  g.textAlign = 'right';
  g.fillText(patientName, W - 24, 36);
  g.fillStyle = '#ffd84a';
  g.font = font(20, true);
  g.textAlign = 'center';
  g.fillText('صورة توضيحية وهمية – ليست صورة طبية حقيقية', W / 2, H - 22);
  return toBlob(c, 'image/jpeg');
}

export interface SearchUnderstanding {
  specialty: string | null;
  city: string | null;
  sort: 'soonest' | 'rating' | 'fee';
  from_symptom: boolean;
}

/** Word rules: used when Claude is not available in this view, and in tests. */
export function understandByRules(sentence: string, specialties: string[], cities: string[]): SearchUnderstanding {
  const t = sentence;
  const words: Record<string, string[]> = {
    باطنة: ['باطن', 'معد', 'قولون', 'سكر', 'ضغط', 'كبد'],
    'أطفال وحديثي الولادة': ['أطفال', 'اطفال', 'طفل', 'ابني', 'بنتي', 'رضيع'],
    'قلب وأوعية دموية': ['قلب', 'صدر', 'خفقان', 'نهجان'],
    جلدية: ['جلد', 'حبوب', 'حكة', 'هرش', 'اكزيما', 'أكزيما'],
  };
  let specialty: string | null = null;
  let fromSymptom = false;
  for (const [sp, ws] of Object.entries(words)) {
    const hit = ws.find((w) => t.includes(w));
    if (hit && specialties.includes(sp)) {
      specialty = sp;
      fromSymptom = !sp.startsWith(hit.slice(0, 3));
      break;
    }
  }
  if (!specialty && /سخون|كحة|برد|حرارة/.test(t)) {
    specialty = /ابني|بنتي|طفل/.test(t) && specialties.includes('أطفال وحديثي الولادة') ? 'أطفال وحديثي الولادة' : 'باطنة';
    fromSymptom = true;
  }
  const city = cities.find((c) => t.includes(c)) ?? null;
  const sort = /أقرب|اقرب|النهارده|بسرعة|حالا/.test(t) ? 'soonest' : /أرخص|ارخص|رخيص/.test(t) ? 'fee' : 'rating';
  return { specialty, city, sort, from_symptom: fromSymptom };
}

/**
 * Turns the patient's own words into search filters. Claude only picks from the
 * listed specialties and cities; it does not diagnose, and the page says so.
 */
export async function understandSearch(sentence: string, specialties: string[], cities: string[], signal?: AbortSignal): Promise<SearchUnderstanding & { by: 'ai' | 'rules' }> {
  const sample = await getSample();
  if (!sample) return { ...understandByRules(sentence, specialties, cities), by: 'rules' };
  const prompt = [
    'A patient in Egypt typed this request (Egyptian Arabic) to find a doctor:',
    JSON.stringify(sentence),
    `Pick the specialty ONLY from this list, or null: ${JSON.stringify(specialties)}.`,
    `Pick the city ONLY from this list, or null: ${JSON.stringify(cities)}.`,
    'sort: "soonest" if they want the nearest/earliest appointment, "fee" if they want the cheapest, otherwise "rating".',
    'from_symptom: true if they described a symptom instead of naming a specialty.',
    'Do not diagnose or give medical advice. Reply with only JSON: {"specialty": string|null, "city": string|null, "sort": "soonest"|"fee"|"rating", "from_symptom": boolean}',
  ].join('\n');
  try {
    const out = await sample.json<SearchUnderstanding>(prompt, { signal });
    return {
      specialty: specialties.includes(out?.specialty ?? '') ? out.specialty : null,
      city: cities.includes(out?.city ?? '') ? out.city : null,
      sort: (['soonest', 'fee', 'rating'] as const).includes(out?.sort) ? out.sort : 'rating',
      from_symptom: !!out?.from_symptom,
      by: 'ai',
    };
  } catch {
    return { ...understandByRules(sentence, specialties, cities), by: 'rules' };
  }
}
