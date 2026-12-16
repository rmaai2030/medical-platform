import { randomInt } from 'crypto';

/**
 * Patient ID shown to people: EG-XXXX-XXXC
 * - 7 random characters from an alphabet without look-alikes (no 0/O, 1/I/L, U)
 * - 1 check character, so a mistyped code is caught before any lookup
 * About 34 billion combinations; uniqueness is still enforced by the database.
 */
export const CODE_ALPHABET = '23456789ABCDEFGHJKMNPQRSTVWXYZ';
const BASE = CODE_ALPHABET.length;

function checkChar(body: string): string {
  let sum = 0;
  for (let i = 0; i < body.length; i++) {
    sum += CODE_ALPHABET.indexOf(body[i]) * (i + 2);
  }
  return CODE_ALPHABET[sum % BASE];
}

export function generatePatientCode(): string {
  let body = '';
  for (let i = 0; i < 7; i++) body += CODE_ALPHABET[randomInt(BASE)];
  const full = body + checkChar(body);
  return `EG-${full.slice(0, 4)}-${full.slice(4)}`;
}

/** Accepts lowercase and missing dashes; returns the canonical form or null. */
export function normalizePatientCode(input: string): string | null {
  if (typeof input !== 'string') return null;
  const s = input.toUpperCase().replace(/[\s-]/g, '');
  const raw = s.startsWith('EG') ? s.slice(2) : s;
  if (raw.length !== 8) return null;
  for (const ch of raw) if (!CODE_ALPHABET.includes(ch)) return null;
  if (checkChar(raw.slice(0, 7)) !== raw[7]) return null;
  return `EG-${raw.slice(0, 4)}-${raw.slice(4)}`;
}
