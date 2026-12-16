import {
  CallHandler,
  ExecutionContext,
  Global,
  HttpException,
  Inject,
  Injectable,
  Logger,
  Module,
  NestInterceptor,
} from '@nestjs/common';
import type { Kysely } from 'kysely';
import { Observable, catchError, concatMap, from, throwError } from 'rxjs';
import { DB } from '../database/database.module';
import type { Database } from '../database/types';
import { AppRequest, clientIp } from '../common/request';

export interface AuditEntry {
  actorUserId?: string | null;
  action: string;
  resourceType?: string | null;
  resourceId?: string | null;
  patientId?: string | null;
  ip?: string | null;
  statusCode?: number | null;
  metadata?: Record<string, unknown>;
}

/** Writes to the append-only audit_logs table. Never store codes, tokens or medical content here. */
@Injectable()
export class AuditService {
  constructor(@Inject(DB) private readonly db: Kysely<Database>) {}

  async record(entry: AuditEntry): Promise<void> {
    await this.db
      .insertInto('audit_logs')
      .values({
        actor_user_id: entry.actorUserId ?? null,
        action: entry.action.slice(0, 120),
        resource_type: entry.resourceType ?? null,
        resource_id: entry.resourceId ?? null,
        patient_id: entry.patientId ?? null,
        ip: entry.ip ?? null,
        status_code: entry.statusCode ?? null,
        metadata: JSON.stringify(entry.metadata ?? {}),
      })
      .execute();
  }
}

/**
 * Records every request made by a logged-in user, successful or not,
 * BEFORE the response is sent. If the audit write fails, the request fails:
 * no access to patient data goes unrecorded.
 */
@Injectable()
export class AuditInterceptor implements NestInterceptor {
  private readonly logger = new Logger('Audit');
  constructor(private readonly audit: AuditService) {}

  intercept(ctx: ExecutionContext, next: CallHandler): Observable<unknown> {
    const req = ctx.switchToHttp().getRequest<AppRequest>();
    if (!req.user) return next.handle();

    const route = (req.route?.path as string | undefined) ?? req.path;
    const write = (statusCode: number) =>
      this.audit.record({
        actorUserId: req.user!.id,
        action: `${req.method} ${route}`,
        resourceType: req.audit?.resourceType,
        resourceId: req.audit?.resourceId,
        patientId: req.audit?.patientId,
        ip: clientIp(req),
        statusCode,
      });

    return next.handle().pipe(
      concatMap((body) => {
        const res = ctx.switchToHttp().getResponse();
        return from(write(res.statusCode ?? 200).then(() => body));
      }),
      catchError((err) => {
        const status = err instanceof HttpException ? err.getStatus() : 500;
        return from(
          write(status).catch((auditErr) => this.logger.error(`Audit write failed: ${auditErr}`)),
        ).pipe(concatMap(() => throwError(() => err)));
      }),
    );
  }
}

@Global()
@Module({ providers: [AuditService, AuditInterceptor], exports: [AuditService, AuditInterceptor] })
export class AuditModule {}
