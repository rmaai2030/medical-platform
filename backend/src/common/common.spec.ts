import { maskPhone, normalizeEgyptianMobile } from './phone';
import { CODE_ALPHABET, generatePatientCode, normalizePatientCode } from './patient-code';
import { loadEnv } from '../config/env';

describe('normalizeEgyptianMobile', () => {
  it.each([
    ['01012345678', '+201012345678'],
    ['011 2345 6789', '+201123456789'],
    ['0122-345-6789', '+201223456789'],
    ['+201512345678', '+201512345678'],
    ['00201012345678', '+201012345678'],
    ['201012345678', '+201012345678'],
    ['1012345678', '+201012345678'],
    ['٠١٠١٢٣٤٥٦٧٨', '+201012345678'],
  ])('accepts %s', (input, expected) => {
    expect(normalizeEgyptianMobile(input)).toBe(expected);
  });

  it.each(['0101234567', '010123456789', '01312345678', '0212345678', '+966501234567', 'abc', ''])('rejects %s', (input) => {
    expect(normalizeEgyptianMobile(input)).toBeNull();
  });

  it('masks numbers for logs', () => {
    expect(maskPhone('+201012345678')).toBe('+20101****678');
  });
});

describe('patient codes', () => {
  it('generates codes in the EG-XXXX-XXXX format that validate', () => {
    for (let i = 0; i < 500; i++) {
      const code = generatePatientCode();
      expect(code).toMatch(new RegExp(`^EG-[${CODE_ALPHABET}]{4}-[${CODE_ALPHABET}]{4}$`));
      expect(normalizePatientCode(code)).toBe(code);
    }
  });

  it('accepts lowercase and missing dashes', () => {
    const code = generatePatientCode();
    expect(normalizePatientCode(code.toLowerCase().replace(/-/g, ''))).toBe(code);
  });

  it('catches a single mistyped character', () => {
    const code = generatePatientCode();
    const chars = code.split('');
    const i = 3; // first character after "EG-"
    chars[i] = CODE_ALPHABET[(CODE_ALPHABET.indexOf(chars[i]) + 1) % CODE_ALPHABET.length];
    expect(normalizePatientCode(chars.join(''))).toBeNull();
  });

  it('rejects look-alike characters', () => {
    expect(normalizePatientCode('EG-0OIL-1234')).toBeNull();
  });
});

describe('loadEnv', () => {
  const base = {
    DATABASE_URL: 'postgresql://x',
    JWT_SECRET: 'a'.repeat(40),
    OTP_PEPPER: 'b'.repeat(40),
  };

  it('loads valid settings with defaults', () => {
    const env = loadEnv(base);
    expect(env.accessTokenTtlSeconds).toBe(900);
    expect(env.smsProvider).toBe('console');
  });

  it('refuses short or placeholder secrets', () => {
    expect(() => loadEnv({ ...base, JWT_SECRET: 'short' })).toThrow(/JWT_SECRET/);
    expect(() => loadEnv({ ...base, OTP_PEPPER: 'change-me-to-another-long-random-string-32-chars' })).toThrow(/OTP_PEPPER/);
  });

  it('refuses the console SMS sender in production', () => {
    expect(() => loadEnv({ ...base, NODE_ENV: 'production' })).toThrow(/development only/);
  });
});
