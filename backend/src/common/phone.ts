/**
 * Egyptian mobile numbers: 010, 011, 012 or 015 followed by 8 digits.
 * Accepts local (01012345678), international (+201012345678, 00201012345678,
 * 201012345678), spaces/dashes, and Arabic-Indic or Persian digits.
 * Returns E.164 (+201012345678) or null if it is not a valid Egyptian mobile.
 */
const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';
const PERSIAN = '۰۱۲۳۴۵۶۷۸۹';

export function toLatinDigits(input: string): string {
  return input.replace(/[٠-٩۰-۹]/g, (ch) => {
    const a = ARABIC_INDIC.indexOf(ch);
    return String(a >= 0 ? a : PERSIAN.indexOf(ch));
  });
}

export function normalizeEgyptianMobile(input: string): string | null {
  if (typeof input !== 'string') return null;
  let s = toLatinDigits(input).replace(/[\s\-().]/g, '');
  if (s.startsWith('+')) s = s.slice(1);
  else if (s.startsWith('00')) s = s.slice(2);

  let national: string;
  if (s.startsWith('20') && s.length === 12) national = '0' + s.slice(2);
  else if (s.length === 11) national = s;
  else if (s.length === 10 && s.startsWith('1')) national = '0' + s;
  else return null;

  if (!/^01[0125]\d{8}$/.test(national)) return null;
  return '+20' + national.slice(1);
}

/** For logs and support screens: +20101****678 */
export function maskPhone(e164: string): string {
  if (e164.length < 8) return '****';
  return e164.slice(0, 6) + '****' + e164.slice(-3);
}
