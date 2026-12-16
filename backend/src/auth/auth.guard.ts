import { CanActivate, ExecutionContext, HttpStatus, Inject, Injectable } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import type { Kysely } from 'kysely';
import { ApiError } from '../common/errors';
import { AppRequest, IS_PUBLIC, ROLES_KEY } from '../common/request';
import { DB } from '../database/database.module';
import type { Database, Role } from '../database/types';

const unauthorized = () => new ApiError(HttpStatus.UNAUTHORIZED, 'UNAUTHORIZED', 'سجّل الدخول أولاً');

/**
 * Applied to every route. A route is closed unless marked @Public().
 * On each request the session and account are re-checked in the database,
 * so logout, suspension or a removed role take effect immediately.
 */
@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    @Inject(DB) private readonly db: Kysely<Database>,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const targets = [ctx.getHandler(), ctx.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(IS_PUBLIC, targets)) return true;

    const req = ctx.switchToHttp().getRequest<AppRequest>();
    const header = req.headers.authorization ?? '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) throw unauthorized();

    let payload: { sub: string; sid: string };
    try {
      payload = await this.jwt.verifyAsync(token);
    } catch {
      throw unauthorized();
    }

    const row = await this.db
      .selectFrom('sessions')
      .innerJoin('users', 'users.id', 'sessions.user_id')
      .select(['users.status', 'sessions.revoked_at', 'sessions.expires_at'])
      .where('sessions.id', '=', payload.sid)
      .where('sessions.user_id', '=', payload.sub)
      .executeTakeFirst();
    if (!row || row.revoked_at || new Date(row.expires_at).getTime() < Date.now()) throw unauthorized();
    if (row.status !== 'active') {
      throw new ApiError(HttpStatus.FORBIDDEN, 'ACCOUNT_SUSPENDED', 'هذا الحساب موقوف. تواصل مع الدعم');
    }

    const roles = (
      await this.db.selectFrom('user_roles').select('role').distinct().where('user_id', '=', payload.sub).execute()
    ).map((r) => r.role);
    req.user = { id: payload.sub, sessionId: payload.sid, roles };

    const required = this.reflector.getAllAndOverride<Role[] | undefined>(ROLES_KEY, targets);
    if (required?.length && !required.some((r) => roles.includes(r))) {
      throw new ApiError(HttpStatus.FORBIDDEN, 'FORBIDDEN', 'ليست لديك صلاحية لهذا الإجراء');
    }
    return true;
  }
}
