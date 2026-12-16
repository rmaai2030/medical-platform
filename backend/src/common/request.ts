import { createParamDecorator, ExecutionContext, SetMetadata } from '@nestjs/common';
import type { Request } from 'express';
import type { Role } from '../database/types';

export interface AuthUser {
  id: string;
  sessionId: string;
  roles: Role[];
}

/** What a handler can add so the audit log knows which patient was touched. */
export interface AuditContext {
  resourceType?: string;
  resourceId?: string;
  patientId?: string;
}

export interface AppRequest extends Request {
  user?: AuthUser;
  audit?: AuditContext;
}

export const IS_PUBLIC = 'isPublic';
/** Marks a route that needs no login (OTP, health, reference lists). */
export const Public = () => SetMetadata(IS_PUBLIC, true);

export const ROLES_KEY = 'roles';
/** Restricts a route to users holding at least one of these roles. */
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);

export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext): AuthUser => {
  const req = ctx.switchToHttp().getRequest<AppRequest>();
  return req.user as AuthUser;
});

export function clientIp(req: Request): string | null {
  return (req.ip ?? req.socket?.remoteAddress ?? null)?.slice(0, 64) ?? null;
}
