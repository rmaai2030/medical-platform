import { BadRequestException, DynamicModule, INestApplication, Module, ValidationPipe } from '@nestjs/common';
import { APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import helmet from 'helmet';
import { AuditInterceptor, AuditModule } from './audit/audit';
import { AuthModule } from './auth/auth.controller';
import { AuthGuard } from './auth/auth.guard';
import { AppConfigModule } from './config/config.module';
import type { AppEnv } from './config/env';
import { DatabaseModule } from './database/database.module';
import { PatientsModule } from './patients/patients';
import { ReferenceModule } from './reference/reference';
import { SmsModule } from './sms/sms';
import { UsersModule } from './users/users';

@Module({})
export class AppModule {
  static forRoot(env?: AppEnv): DynamicModule {
    return {
      module: AppModule,
      imports: [
        AppConfigModule.forRoot(env),
        DatabaseModule,
        // Per-IP request limits. Off in automated tests only, where every request shares one IP;
        // the per-number OTP limits in AuthService stay active everywhere.
        ThrottlerModule.forRoot({
          throttlers: [{ name: 'default', ttl: 60_000, limit: 120 }],
          skipIf: () => (env?.nodeEnv ?? process.env.NODE_ENV) === 'test',
        }),
        SmsModule,
        AuditModule,
        AuthModule,
        PatientsModule,
        UsersModule,
        ReferenceModule,
      ],
      providers: [
        { provide: APP_GUARD, useClass: ThrottlerGuard },
        { provide: APP_GUARD, useClass: AuthGuard },
        { provide: APP_INTERCEPTOR, useClass: AuditInterceptor },
      ],
    };
  }
}

/** Shared by main.ts and the tests so both run the exact same setup. */
export function configureApp(app: INestApplication): void {
  app.use(helmet());
  app.setGlobalPrefix('api/v1', { exclude: ['health'] });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      exceptionFactory: (errors) =>
        new BadRequestException({
          statusCode: 400,
          code: 'VALIDATION_ERROR',
          message: 'بعض البيانات غير صحيحة',
          details: errors.map((e) => ({ field: e.property, messages: Object.values(e.constraints ?? {}) })),
        }),
    }),
  );
}
