import { Controller, Get, Inject, Module } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import type { Kysely } from 'kysely';
import { AuthUser, CurrentUser } from '../common/request';
import { DB } from '../database/database.module';
import type { Database } from '../database/types';
import { PatientsModule, PatientsService } from '../patients/patients';

@ApiTags('me')
@ApiBearerAuth()
@Controller('me')
export class MeController {
  constructor(
    @Inject(DB) private readonly db: Kysely<Database>,
    private readonly patients: PatientsService,
  ) {}

  /** Everything the app needs right after login to decide which screens to show. */
  @Get()
  async me(@CurrentUser() user: AuthUser) {
    const account = await this.db
      .selectFrom('users')
      .select(['id', 'phone', 'created_at'])
      .where('id', '=', user.id)
      .executeTakeFirstOrThrow();
    return {
      id: account.id,
      phone: account.phone,
      createdAt: account.created_at,
      roles: user.roles,
      profiles: await this.patients.listManaged(user.id),
    };
  }
}

@Module({ imports: [PatientsModule], controllers: [MeController] })
export class UsersModule {}
