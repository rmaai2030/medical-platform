/**
 * Reads and validates environment variables once at startup.
 * The app refuses to start with a missing or weak secret, so a
 * misconfigured server never runs with defaults.
 */
export interface AppEnv {
  nodeEnv: 'development' | 'test' | 'production';
  port: number;
  databaseUrl: string;
  jwtSecret: string;
  otpPepper: string;
  accessTokenTtlSeconds: number;
  refreshTokenTtlDays: number;
  smsProvider: 'console';
}

const MIN_SECRET_LENGTH = 32;

function required(source: Record<string, string | undefined>, key: string): string {
  const value = source[key];
  if (!value || value.trim() === '') {
    throw new Error(`Missing required environment variable: ${key}`);
  }
  return value.trim();
}

function secret(source: Record<string, string | undefined>, key: string): string {
  const value = required(source, key);
  if (value.length < MIN_SECRET_LENGTH || value.startsWith('change-me')) {
    throw new Error(`${key} must be a random value of at least ${MIN_SECRET_LENGTH} characters`);
  }
  return value;
}

function positiveInt(source: Record<string, string | undefined>, key: string, fallback: number): number {
  const raw = source[key];
  if (raw === undefined || raw === '') return fallback;
  const n = Number(raw);
  if (!Number.isInteger(n) || n <= 0) throw new Error(`${key} must be a positive integer`);
  return n;
}

export function loadEnv(source: Record<string, string | undefined> = process.env): AppEnv {
  const nodeEnv = (source.NODE_ENV ?? 'development') as AppEnv['nodeEnv'];
  if (!['development', 'test', 'production'].includes(nodeEnv)) {
    throw new Error('NODE_ENV must be development, test or production');
  }
  const smsProvider = (source.SMS_PROVIDER ?? 'console') as AppEnv['smsProvider'];
  if (smsProvider !== 'console') {
    throw new Error(`Unsupported SMS_PROVIDER: ${smsProvider}`);
  }
  if (nodeEnv === 'production' && smsProvider === 'console') {
    throw new Error('SMS_PROVIDER=console is for development only and cannot run in production');
  }
  return {
    nodeEnv,
    port: positiveInt(source, 'PORT', 3000),
    databaseUrl: required(source, 'DATABASE_URL'),
    jwtSecret: secret(source, 'JWT_SECRET'),
    otpPepper: secret(source, 'OTP_PEPPER'),
    accessTokenTtlSeconds: positiveInt(source, 'ACCESS_TOKEN_TTL_SECONDS', 900),
    refreshTokenTtlDays: positiveInt(source, 'REFRESH_TOKEN_TTL_DAYS', 60),
    smsProvider,
  };
}

export const APP_ENV = Symbol('APP_ENV');
