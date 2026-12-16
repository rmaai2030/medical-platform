import { Body, Controller, Get, HttpStatus, Inject, Injectable, Module, Post, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiPropertyOptional, ApiTags } from '@nestjs/swagger';
import { IsIn, IsInt, IsISO8601, IsOptional, IsString, Length, Max, Min } from 'class-validator';
import type { Kysely } from 'kysely';
import { ApiError } from '../common/errors';
import { generatePatientCode } from '../common/patient-code';
import { AppRequest, AuthUser, CurrentUser, Roles } from '../common/request';
import { DB } from '../database/database.module';
import type { Database, Gender } from '../database/types';

class CreateOwnProfileDto {
  @ApiProperty({ example: 'محمد أحمد علي' })
  @IsString({ message: 'الاسم مطلوب' })
  @Length(3, 160, { message: 'اكتب الاسم كاملاً' })
  fullName!: string;

  @ApiProperty({ example: '1990-05-14' })
  @IsISO8601({ strict: true }, { message: 'تاريخ الميلاد غير صحيح' })
  birthDate!: string;

  @ApiProperty({ enum: ['male', 'female'] })
  @IsIn(['male', 'female'], { message: 'اختر النوع' })
  gender!: Gender;

  @ApiPropertyOptional({ example: 5 })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(27)
  governorateId?: number;
}

export interface PatientView {
  id: string;
  patientCode: string;
  fullName: string;
  birthDate: string;
  gender: Gender;
  governorateId: number | null;
  relation: string;
}

@Injectable()
export class PatientsService {
  constructor(@Inject(DB) private readonly db: Kysely<Database>) {}

  /** Profiles this account manages: its own and, later, family members'. */
  async listManaged(userId: string): Promise<PatientView[]> {
    const rows = await this.db
      .selectFrom('patient_managers as pm')
      .innerJoin('patients as p', 'p.id', 'pm.patient_id')
      .select(['p.id', 'p.patient_code', 'p.full_name', 'p.birth_date', 'p.gender', 'p.governorate_id', 'pm.relation'])
      .where('pm.user_id', '=', userId)
      .orderBy('pm.created_at')
      .execute();
    return rows.map((r) => ({
      id: r.id,
      patientCode: r.patient_code,
      fullName: r.full_name,
      birthDate: String(r.birth_date),
      gender: r.gender,
      governorateId: r.governorate_id,
      relation: r.relation,
    }));
  }

  async getOwn(userId: string): Promise<PatientView | null> {
    const all = await this.listManaged(userId);
    return all.find((p) => p.relation === 'self') ?? null;
  }

  async createOwn(userId: string, dto: CreateOwnProfileDto): Promise<PatientView> {
    const birth = new Date(`${dto.birthDate}T00:00:00Z`);
    const today = new Date();
    if (Number.isNaN(birth.getTime()) || birth > today || today.getUTCFullYear() - birth.getUTCFullYear() > 120) {
      throw new ApiError(HttpStatus.BAD_REQUEST, 'INVALID_BIRTH_DATE', 'تاريخ الميلاد غير صحيح');
    }
    if (await this.getOwn(userId)) {
      throw new ApiError(HttpStatus.CONFLICT, 'PROFILE_EXISTS', 'لديك ملف طبي بالفعل');
    }

    // Random codes can collide (very rarely); retry with a new one.
    for (let attempt = 0; attempt < 5; attempt++) {
      const code = generatePatientCode();
      try {
        const id = await this.db.transaction().execute(async (trx) => {
          const p = await trx
            .insertInto('patients')
            .values({
              patient_code: code,
              full_name: dto.fullName.trim(),
              birth_date: dto.birthDate,
              gender: dto.gender,
              governorate_id: dto.governorateId ?? null,
              created_by: userId,
              updated_at: new Date(),
            })
            .returning('id')
            .executeTakeFirstOrThrow();
          await trx
            .insertInto('patient_managers')
            .values({ patient_id: p.id, user_id: userId, relation: 'self', can_consent: true })
            .execute();
          return p.id;
        });
        return (await this.listManaged(userId)).find((x) => x.id === id)!;
      } catch (err: any) {
        if (err?.code === '23505' && String(err?.constraint ?? '').includes('patient_code')) continue;
        if (err?.code === '23505' && String(err?.constraint ?? '').includes('one_self')) {
          throw new ApiError(HttpStatus.CONFLICT, 'PROFILE_EXISTS', 'لديك ملف طبي بالفعل');
        }
        throw err;
      }
    }
    throw new Error('Could not allocate a unique patient code');
  }
}

@ApiTags('patients')
@ApiBearerAuth()
@Controller('patients')
@Roles('patient')
export class PatientsController {
  constructor(private readonly patients: PatientsService) {}

  @Get()
  list(@CurrentUser() user: AuthUser) {
    return this.patients.listManaged(user.id);
  }

  @Get('me')
  async getOwn(@CurrentUser() user: AuthUser, @Req() req: AppRequest) {
    const p = await this.patients.getOwn(user.id);
    if (!p) throw new ApiError(HttpStatus.NOT_FOUND, 'PROFILE_NOT_FOUND', 'لم تُنشئ ملفك الطبي بعد');
    req.audit = { resourceType: 'patient', resourceId: p.id, patientId: p.id };
    return p;
  }

  @Post('me')
  async createOwn(@CurrentUser() user: AuthUser, @Body() dto: CreateOwnProfileDto, @Req() req: AppRequest) {
    const p = await this.patients.createOwn(user.id, dto);
    req.audit = { resourceType: 'patient', resourceId: p.id, patientId: p.id };
    return p;
  }
}

@Module({ controllers: [PatientsController], providers: [PatientsService], exports: [PatientsService] })
export class PatientsModule {}
