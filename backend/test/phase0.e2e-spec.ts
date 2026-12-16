import 'reflect-metadata';
import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Kysely, sql } from 'kysely';
import request from 'supertest';
import { AppModule, configureApp } from '../src/app.module';
import { loadEnv } from '../src/config/env';
import { createDb, migrateToLatest } from '../src/database/connection';
import type { Database } from '../src/database/types';
import { ConsoleSmsSender } from '../src/sms/sms';

const DB_URL = process.env.TEST_DATABASE_URL!;

describe('Phase 0: login, accounts, patient profile, audit', () => {
  let app: INestApplication;
  let db: Kysely<Database>;
  let sms: ConsoleSmsSender;
  let http: ReturnType<typeof request>;

  const codeFor = (phoneE164: string) => {
    const msg = sms.lastMessageTo(phoneE164);
    const m = msg?.match(/\d{6}/);
    if (!m) throw new Error(`No OTP sent to ${phoneE164}`);
    return m[0];
  };

  async function login(local: string, e164: string) {
    await http.post('/api/v1/auth/otp/request').send({ phone: local }).expect(200);
    const res = await http.post('/api/v1/auth/otp/verify').send({ phone: local, code: codeFor(e164) }).expect(200);
    return res.body as { accessToken: string; refreshToken: string; user: { id: string; isNew: boolean; roles: string[] } };
  }

  beforeAll(async () => {
    // Fresh schema for every run.
    const admin = createDb(DB_URL);
    await sql`drop schema if exists public cascade`.execute(admin);
    await sql`create schema public`.execute(admin);
    await migrateToLatest(admin);
    await admin.destroy();

    const env = loadEnv({
      NODE_ENV: 'test',
      DATABASE_URL: DB_URL,
      JWT_SECRET: 'test-jwt-secret-0123456789-0123456789-abcdef',
      OTP_PEPPER: 'test-otp-pepper-0123456789-0123456789-abcdef',
    });
    const moduleRef = await Test.createTestingModule({ imports: [AppModule.forRoot(env)] }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    sms = app.get(ConsoleSmsSender);
    http = request(app.getHttpServer());
    db = createDb(DB_URL);
  });

  afterAll(async () => {
    await db?.destroy();
    await app?.close();
  });

  it('serves health and reference lists without login', async () => {
    await http.get('/health').expect(200, { status: 'ok' });
    const gov = await http.get('/api/v1/reference/governorates').expect(200);
    expect(gov.body).toHaveLength(27);
    expect(gov.body[4]).toEqual({ id: 5, nameAr: 'الدقهلية', nameEn: 'Dakahlia' });
    const spec = await http.get('/api/v1/reference/specialties').expect(200);
    expect(spec.body.length).toBeGreaterThan(10);
  });

  it('rejects a non-Egyptian or malformed number with an Arabic message', async () => {
    const res = await http.post('/api/v1/auth/otp/request').send({ phone: '0501234567' }).expect(400);
    expect(res.body.code).toBe('INVALID_PHONE');
    expect(res.body.message).toMatch(/رقم/);
  });

  it('signs up a new patient by OTP, then recognises the same account on the next login', async () => {
    const first = await login('01011111111', '+201011111111');
    expect(first.user.isNew).toBe(true);
    expect(first.user.roles).toEqual(['patient']);

    // OTP codes are stored hashed, never in plain text.
    const stored = await db.selectFrom('otp_requests').select('code_hash').where('phone', '=', '+201011111111').execute();
    expect(stored.every((r) => /^[0-9a-f]{64}$/.test(r.code_hash))).toBe(true);

    await db.updateTable('otp_requests').set({ created_at: sql`now() - interval '2 minutes'` } as any).where('phone', '=', '+201011111111').execute();
    const second = await login('+20 101 111 1111', '+201011111111');
    expect(second.user.isNew).toBe(false);
    expect(second.user.id).toBe(first.user.id);
  });

  it('enforces a resend cooldown', async () => {
    await http.post('/api/v1/auth/otp/request').send({ phone: '01022222222' }).expect(200);
    const res = await http.post('/api/v1/auth/otp/request').send({ phone: '01022222222' }).expect(429);
    expect(res.body.code).toBe('OTP_COOLDOWN');
    expect(res.body.details.retryAfterSeconds).toBeGreaterThan(0);
  });

  it('allows at most 3 codes per number in 10 minutes', async () => {
    for (let i = 0; i < 3; i++) {
      await http.post('/api/v1/auth/otp/request').send({ phone: '01099999999' }).expect(200);
      // Step past the 60-second cooldown without waiting.
      await db.updateTable('otp_requests').set({ created_at: sql`created_at - interval '61 seconds'` } as any).where('phone', '=', '+201099999999').execute();
    }
    const res = await http.post('/api/v1/auth/otp/request').send({ phone: '01099999999' }).expect(429);
    expect(res.body.code).toBe('OTP_RATE_LIMITED');
  });

  it('locks a code after 5 wrong attempts, even if the right code is sent afterwards', async () => {
    await http.post('/api/v1/auth/otp/request').send({ phone: '01033333333' }).expect(200);
    const right = codeFor('+201033333333');
    const wrong = right === '000000' ? '111111' : '000000';
    for (let i = 4; i >= 0; i--) {
      const r = await http.post('/api/v1/auth/otp/verify').send({ phone: '01033333333', code: wrong }).expect(400);
      expect(r.body.code).toBe('OTP_INVALID');
      expect(r.body.details.attemptsLeft).toBe(i);
    }
    const locked = await http.post('/api/v1/auth/otp/verify').send({ phone: '01033333333', code: right }).expect(429);
    expect(locked.body.code).toBe('OTP_TOO_MANY_ATTEMPTS');
  });

  it('rejects an expired code and a code that was already used', async () => {
    await http.post('/api/v1/auth/otp/request').send({ phone: '01044444444' }).expect(200);
    const code = codeFor('+201044444444');
    await db.updateTable('otp_requests').set({ expires_at: sql`now() - interval '1 second'` } as any).where('phone', '=', '+201044444444').execute();
    const expired = await http.post('/api/v1/auth/otp/verify').send({ phone: '01044444444', code }).expect(400);
    expect(expired.body.code).toBe('OTP_EXPIRED');

    await db.updateTable('otp_requests').set({ created_at: sql`now() - interval '2 minutes'` } as any).where('phone', '=', '+201044444444').execute();
    await http.post('/api/v1/auth/otp/request').send({ phone: '01044444444' }).expect(200);
    const fresh = codeFor('+201044444444');
    await http.post('/api/v1/auth/otp/verify').send({ phone: '01044444444', code: fresh }).expect(200);
    const reused = await http.post('/api/v1/auth/otp/verify').send({ phone: '01044444444', code: fresh }).expect(400);
    expect(reused.body.code).toBe('OTP_EXPIRED');
  });

  it('closes every route without a valid token', async () => {
    const res = await http.get('/api/v1/me').expect(401);
    expect(res.body.code).toBe('UNAUTHORIZED');
    await http.get('/api/v1/me').set('Authorization', 'Bearer not-a-token').expect(401);
  });

  it('creates the patient profile once, with a valid Patient ID, and audits every access', async () => {
    const s = await login('01055555555', '+201055555555');
    const auth = { Authorization: `Bearer ${s.accessToken}` };

    await http.get('/api/v1/patients/me').set(auth).expect(404);

    const bad = await http.post('/api/v1/patients/me').set(auth).send({ fullName: 'ع', birthDate: '2090-01-01', gender: 'x' }).expect(400);
    expect(bad.body.code).toBe('VALIDATION_ERROR');

    const future = await http.post('/api/v1/patients/me').set(auth).send({ fullName: 'اسم تجريبي', birthDate: '2090-01-01', gender: 'male' }).expect(400);
    expect(future.body.code).toBe('INVALID_BIRTH_DATE');

    const created = await http
      .post('/api/v1/patients/me')
      .set(auth)
      .send({ fullName: 'مريض اختبار', birthDate: '1990-05-14', gender: 'male', governorateId: 5 })
      .expect(201);
    expect(created.body.patientCode).toMatch(/^EG-[A-Z0-9]{4}-[A-Z0-9]{4}$/);
    expect(created.body.birthDate).toBe('1990-05-14');
    expect(created.body.relation).toBe('self');

    const dup = await http.post('/api/v1/patients/me').set(auth).send({ fullName: 'مريض اختبار', birthDate: '1990-05-14', gender: 'male' }).expect(409);
    expect(dup.body.code).toBe('PROFILE_EXISTS');

    await http.get('/api/v1/patients/me').set(auth).expect(200);
    const me = await http.get('/api/v1/me').set(auth).expect(200);
    expect(me.body.profiles).toHaveLength(1);

    const audit = await db
      .selectFrom('audit_logs')
      .select(['action', 'patient_id', 'status_code'])
      .where('actor_user_id', '=', s.user.id)
      .orderBy('id')
      .execute();
    const actions = audit.map((a) => `${a.action} ${a.status_code ?? ''}`.trim());
    expect(actions).toEqual(
      expect.arrayContaining([
        'auth.signup',
        'GET /api/v1/patients/me 404',
        'POST /api/v1/patients/me 400',
        'POST /api/v1/patients/me 201',
        'POST /api/v1/patients/me 409',
        'GET /api/v1/patients/me 200',
        'GET /api/v1/me 200',
      ]),
    );
    const readOwn = audit.find((a) => a.action === 'GET /api/v1/patients/me' && a.status_code === 200);
    expect(readOwn?.patient_id).toBe(created.body.id);
  });

  it('keeps the audit log append-only at the database level', async () => {
    await expect(sql`update audit_logs set action = 'tampered'`.execute(db)).rejects.toThrow(/append-only/);
    await expect(sql`delete from audit_logs`.execute(db)).rejects.toThrow(/append-only/);
  });

  it('rotates refresh tokens and makes the old one useless', async () => {
    const s = await login('01066666666', '+201066666666');
    const r1 = await http.post('/api/v1/auth/refresh').send({ refreshToken: s.refreshToken }).expect(200);
    expect(r1.body.refreshToken).not.toBe(s.refreshToken);
    const reused = await http.post('/api/v1/auth/refresh').send({ refreshToken: s.refreshToken }).expect(401);
    expect(reused.body.code).toBe('SESSION_INVALID');
    await http.get('/api/v1/me').set('Authorization', `Bearer ${r1.body.accessToken}`).expect(200);
  });

  it('ends access immediately on logout', async () => {
    const s = await login('01077777777', '+201077777777');
    const auth = { Authorization: `Bearer ${s.accessToken}` };
    await http.post('/api/v1/auth/logout').set(auth).expect(204);
    await http.get('/api/v1/me').set(auth).expect(401);
    await http.post('/api/v1/auth/refresh').send({ refreshToken: s.refreshToken }).expect(401);
  });

  it('blocks a suspended account and a missing role', async () => {
    const s = await login('01088888888', '+201088888888');
    const auth = { Authorization: `Bearer ${s.accessToken}` };

    await db.deleteFrom('user_roles').where('user_id', '=', s.user.id).execute();
    const noRole = await http.get('/api/v1/patients/me').set(auth).expect(403);
    expect(noRole.body.code).toBe('FORBIDDEN');

    await db.updateTable('users').set({ status: 'suspended' }).where('id', '=', s.user.id).execute();
    const suspended = await http.get('/api/v1/me').set(auth).expect(403);
    expect(suspended.body.code).toBe('ACCOUNT_SUSPENDED');
  });
});
