import { Controller, Get, HttpStatus, Inject, Module } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { Kysely, sql } from 'kysely';
import { ApiError } from '../common/errors';
import { Public } from '../common/request';
import { DB } from '../database/database.module';
import type { Database } from '../database/types';

@ApiTags('reference')
@Controller()
export class ReferenceController {
  constructor(@Inject(DB) private readonly db: Kysely<Database>) {}

  @Public()
  @Get('reference/governorates')
  governorates() {
    return this.db
      .selectFrom('governorates')
      .select(['id', 'name_ar as nameAr', 'name_en as nameEn'])
      .orderBy('id')
      .execute();
  }

  @Public()
  @Get('reference/specialties')
  specialties() {
    return this.db
      .selectFrom('specialties')
      .select(['id', 'name_ar as nameAr', 'name_en as nameEn'])
      .orderBy('id')
      .execute();
  }

  /** For uptime monitoring: checks that the database answers. */
  @Public()
  @Get('health')
  async health() {
    try {
      await sql`select 1`.execute(this.db);
      return { status: 'ok' };
    } catch {
      throw new ApiError(HttpStatus.SERVICE_UNAVAILABLE, 'DB_UNAVAILABLE', 'الخدمة غير متاحة حالياً');
    }
  }
}

@Module({ controllers: [ReferenceController] })
export class ReferenceModule {}
