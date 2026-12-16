import { HttpStatus, Inject, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'crypto';
import { Kysely, sql } from 'kysely';
import { AuditService } from '../audit/audit';
import { ApiError } from '../common/errors';
import { maskPhone, normalizeEgyptianMobile } from '../common/phone';
import { APP_ENV, AppEnv } from '../config/env';
import { DB } from '../database/database.module';
import type { Database, Role } from '../database/types';
import { SMS_SENDER, SmsSender } from '../sms/sms';

export const OTP_TTL_SECONDS = 300;
export const OTP_RESEND_COOLDOWN_SECONDS = 60;
export const OTP_MAX_PER_PHONE_10_MIN = 3;
export const OTP_MAX_PER_IP_HOUR = 20;
export const OTP_MAX_ATTEMPTS = 5;

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export interface LoginResult extends TokenPair {
  user: { id: string; phone: string; roles: Role[]; isNew: boolean };
}

const sha256 = (value: string) => createHash('sha256').update(value).digest('hex');

@Injectable()
export class AuthService {
  constructor(
    @Inject(DB) private readonly db: Kysely<Database>,
    @Inject(APP_ENV) private readonly env: AppEnv,
    @Inject(SMS_SENDER) private readonly sms: SmsSender,
    private readonly jwt: JwtService,
    private readonly audit: AuditService,
  ) {}

  private requirePhone(raw: string): string {
    const phone = normalizeEgyptianMobile(raw);
    if (!phone) {
      throw new ApiError(HttpStatus.BAD_REQUEST, 'INVALID_PHONE', 'رقم الموبايل غير صحيح. اكتب رقماً مصرياً مثل 01012345678');
    }
    return phone;
  }

  private hashCode(phone: string, code: string): string {
    return createHmac('sha256', this.env.otpPepper).update(`${phone}:${code}`).digest('hex');
  }

  async requestOtp(rawPhone: string, ip: string | null) {
    const phone = this.requirePhone(rawPhone);

    const recent = await this.db
      .selectFrom('otp_requests')
      .select(['created_at'])
      .where('phone', '=', phone)
      .where('created_at', '>', sql<Date>`now() - interval '10 minutes'`)
      .orderBy('created_at', 'desc')
      .execute();

    if (recent.length > 0) {
      const ageSeconds = (Date.now() - new Date(recent[0].created_at).getTime()) / 1000;
      if (ageSeconds < OTP_RESEND_COOLDOWN_SECONDS) {
        const retryAfter = Math.ceil(OTP_RESEND_COOLDOWN_SECONDS - ageSeconds);
        throw new ApiError(HttpStatus.TOO_MANY_REQUESTS, 'OTP_COOLDOWN', `انتظر ${retryAfter} ثانية قبل طلب رمز جديد`, {
          retryAfterSeconds: retryAfter,
        });
      }
    }
    if (recent.length >= OTP_MAX_PER_PHONE_10_MIN) {
      throw new ApiError(HttpStatus.TOO_MANY_REQUESTS, 'OTP_RATE_LIMITED', 'طلبات كثيرة لهذا الرقم. حاول بعد 10 دقائق');
    }
    if (ip) {
      const { count } = await this.db
        .selectFrom('otp_requests')
        .select((eb) => eb.fn.countAll<string>().as('count'))
        .where('ip', '=', ip)
        .where('created_at', '>', sql<Date>`now() - interval '1 hour'`)
        .executeTakeFirstOrThrow();
      if (Number(count) >= OTP_MAX_PER_IP_HOUR) {
        throw new ApiError(HttpStatus.TOO_MANY_REQUESTS, 'OTP_RATE_LIMITED', 'طلبات كثيرة من هذا الجهاز. حاول لاحقاً');
      }
    }

    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    await this.db
      .insertInto('otp_requests')
      .values({
        phone,
        code_hash: this.hashCode(phone, code),
        expires_at: new Date(Date.now() + OTP_TTL_SECONDS * 1000),
        ip,
      })
      .execute();

    await this.sms.send(phone, `رمز الدخول: ${code}\nلا تشاركه مع أي شخص.`);
    await this.audit.record({ action: 'auth.otp_requested', ip, metadata: { phone: maskPhone(phone) } });

    return { expiresInSeconds: OTP_TTL_SECONDS, resendAfterSeconds: OTP_RESEND_COOLDOWN_SECONDS };
  }

  async verifyOtp(rawPhone: string, code: string, deviceLabel: string | undefined, ip: string | null): Promise<LoginResult> {
    const phone = this.requirePhone(rawPhone);

    const otp = await this.db
      .selectFrom('otp_requests')
      .selectAll()
      .where('phone', '=', phone)
      .where('consumed_at', 'is', null)
      .orderBy('created_at', 'desc')
      .limit(1)
      .executeTakeFirst();

    if (!otp || new Date(otp.expires_at).getTime() < Date.now()) {
      throw new ApiError(HttpStatus.BAD_REQUEST, 'OTP_EXPIRED', 'انتهت صلاحية الرمز. اطلب رمزاً جديداً');
    }

    // Count the attempt first and atomically, so parallel guesses cannot exceed the limit.
    const counted = await this.db
      .updateTable('otp_requests')
      .set((eb) => ({ attempts: eb('attempts', '+', 1) }))
      .where('id', '=', otp.id)
      .where('attempts', '<', OTP_MAX_ATTEMPTS)
      .returning(['attempts'])
      .executeTakeFirst();
    if (!counted) {
      throw new ApiError(HttpStatus.TOO_MANY_REQUESTS, 'OTP_TOO_MANY_ATTEMPTS', 'محاولات خاطئة كثيرة. اطلب رمزاً جديداً');
    }

    const expected = Buffer.from(otp.code_hash, 'hex');
    const actual = Buffer.from(this.hashCode(phone, String(code ?? '')), 'hex');
    if (expected.length !== actual.length || !timingSafeEqual(expected, actual)) {
      await this.audit.record({ action: 'auth.otp_failed', ip, metadata: { phone: maskPhone(phone) } });
      const attemptsLeft = OTP_MAX_ATTEMPTS - counted.attempts;
      throw new ApiError(HttpStatus.BAD_REQUEST, 'OTP_INVALID', 'الرمز غير صحيح', { attemptsLeft });
    }

    const consumed = await this.db
      .updateTable('otp_requests')
      .set({ consumed_at: new Date() })
      .where('id', '=', otp.id)
      .where('consumed_at', 'is', null)
      .returning(['id'])
      .executeTakeFirst();
    if (!consumed) {
      throw new ApiError(HttpStatus.BAD_REQUEST, 'OTP_EXPIRED', 'انتهت صلاحية الرمز. اطلب رمزاً جديداً');
    }

    const result = await this.db.transaction().execute(async (trx) => {
      const existing = await trx.selectFrom('users').select(['id', 'status']).where('phone', '=', phone).executeTakeFirst();
      let userId: string;
      let isNew = false;
      if (existing) {
        if (existing.status !== 'active') {
          throw new ApiError(HttpStatus.FORBIDDEN, 'ACCOUNT_SUSPENDED', 'هذا الحساب موقوف. تواصل مع الدعم');
        }
        userId = existing.id;
        await trx.updateTable('users').set({ last_login_at: new Date() }).where('id', '=', userId).execute();
      } else {
        const created = await trx
          .insertInto('users')
          .values({ phone, last_login_at: new Date() })
          .returning(['id'])
          .executeTakeFirstOrThrow();
        userId = created.id;
        isNew = true;
        await trx.insertInto('user_roles').values({ user_id: userId, role: 'patient', organization_id: null }).execute();
      }
      const tokens = await this.createSession(trx, userId, deviceLabel);
      const roles = await this.rolesOf(trx, userId);
      return { tokens, userId, isNew, roles };
    });

    await this.audit.record({
      actorUserId: result.userId,
      action: result.isNew ? 'auth.signup' : 'auth.login',
      ip,
    });

    return { ...result.tokens, user: { id: result.userId, phone, roles: result.roles, isNew: result.isNew } };
  }

  async refresh(refreshToken: string, ip: string | null): Promise<TokenPair> {
    const oldHash = sha256(String(refreshToken ?? ''));
    const session = await this.db
      .selectFrom('sessions')
      .innerJoin('users', 'users.id', 'sessions.user_id')
      .select(['sessions.id', 'sessions.user_id', 'sessions.expires_at', 'sessions.revoked_at', 'users.status'])
      .where('sessions.refresh_token_hash', '=', oldHash)
      .executeTakeFirst();

    if (!session || session.revoked_at || new Date(session.expires_at).getTime() < Date.now() || session.status !== 'active') {
      throw new ApiError(HttpStatus.UNAUTHORIZED, 'SESSION_INVALID', 'انتهت الجلسة. سجّل الدخول مرة أخرى');
    }

    // Rotate: the old refresh token stops working the moment a new one is issued.
    const newRefresh = randomBytes(32).toString('base64url');
    const rotated = await this.db
      .updateTable('sessions')
      .set({ refresh_token_hash: sha256(newRefresh), last_used_at: new Date() })
      .where('id', '=', session.id)
      .where('refresh_token_hash', '=', oldHash)
      .returning(['id'])
      .executeTakeFirst();
    if (!rotated) {
      throw new ApiError(HttpStatus.UNAUTHORIZED, 'SESSION_INVALID', 'انتهت الجلسة. سجّل الدخول مرة أخرى');
    }

    await this.audit.record({ actorUserId: session.user_id, action: 'auth.refresh', ip });
    return {
      accessToken: await this.signAccess(session.user_id, session.id),
      refreshToken: newRefresh,
      expiresIn: this.env.accessTokenTtlSeconds,
    };
  }

  async logout(sessionId: string): Promise<void> {
    await this.db.updateTable('sessions').set({ revoked_at: new Date() }).where('id', '=', sessionId).where('revoked_at', 'is', null).execute();
  }

  async logoutAll(userId: string): Promise<void> {
    await this.db.updateTable('sessions').set({ revoked_at: new Date() }).where('user_id', '=', userId).where('revoked_at', 'is', null).execute();
  }

  private async createSession(trx: Kysely<Database>, userId: string, deviceLabel?: string): Promise<TokenPair> {
    const refreshToken = randomBytes(32).toString('base64url');
    const session = await trx
      .insertInto('sessions')
      .values({
        user_id: userId,
        refresh_token_hash: sha256(refreshToken),
        device_label: deviceLabel?.slice(0, 120) ?? null,
        expires_at: new Date(Date.now() + this.env.refreshTokenTtlDays * 86_400_000),
      })
      .returning(['id'])
      .executeTakeFirstOrThrow();
    return {
      accessToken: await this.signAccess(userId, session.id),
      refreshToken,
      expiresIn: this.env.accessTokenTtlSeconds,
    };
  }

  private signAccess(userId: string, sessionId: string): Promise<string> {
    return this.jwt.signAsync({ sub: userId, sid: sessionId }, { expiresIn: this.env.accessTokenTtlSeconds });
  }

  async rolesOf(db: Kysely<Database>, userId: string): Promise<Role[]> {
    const rows = await db.selectFrom('user_roles').select('role').distinct().where('user_id', '=', userId).execute();
    return rows.map((r) => r.role);
  }
}
