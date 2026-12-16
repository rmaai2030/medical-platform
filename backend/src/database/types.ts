import type { ColumnType, Generated, Insertable, Selectable } from 'kysely';

/** Timestamps are written by the database and read back as Date. */
type CreatedAt = ColumnType<Date, never, never>;
type Timestamp = ColumnType<Date, Date | string, Date | string>;

export const ROLES = ['patient', 'doctor', 'org_owner', 'org_staff', 'platform_admin', 'super_admin'] as const;
export type Role = (typeof ROLES)[number];

export type UserStatus = 'active' | 'suspended';
export type Gender = 'male' | 'female';
export type PatientRelation = 'self' | 'parent' | 'child' | 'spouse' | 'guardian' | 'other';

export interface UsersTable {
  id: Generated<string>;
  phone: string;
  status: Generated<UserStatus>;
  created_at: CreatedAt;
  last_login_at: Timestamp | null;
}

export interface UserRolesTable {
  user_id: string;
  role: Role;
  organization_id: string | null;
  created_at: CreatedAt;
}

export interface OtpRequestsTable {
  id: Generated<string>;
  phone: string;
  code_hash: string;
  expires_at: Timestamp;
  attempts: Generated<number>;
  consumed_at: Timestamp | null;
  ip: string | null;
  created_at: CreatedAt;
}

export interface SessionsTable {
  id: Generated<string>;
  user_id: string;
  refresh_token_hash: string;
  device_label: string | null;
  expires_at: Timestamp;
  revoked_at: Timestamp | null;
  created_at: CreatedAt;
  last_used_at: Timestamp | null;
}

export interface GovernoratesTable {
  id: number;
  name_ar: string;
  name_en: string;
}

export interface SpecialtiesTable {
  id: Generated<number>;
  name_ar: string;
  name_en: string;
}

export interface PatientsTable {
  id: Generated<string>;
  patient_code: string;
  full_name: string;
  birth_date: ColumnType<Date, string, string>;
  gender: Gender;
  governorate_id: number | null;
  created_by: string;
  created_at: CreatedAt;
  updated_at: Timestamp;
}

export interface PatientManagersTable {
  patient_id: string;
  user_id: string;
  relation: PatientRelation;
  can_consent: boolean;
  created_at: CreatedAt;
}

export interface AuditLogsTable {
  id: Generated<string>;
  actor_user_id: string | null;
  action: string;
  resource_type: string | null;
  resource_id: string | null;
  patient_id: string | null;
  ip: string | null;
  status_code: number | null;
  metadata: ColumnType<Record<string, unknown>, string | undefined, never>;
  created_at: CreatedAt;
}

export interface Database {
  users: UsersTable;
  user_roles: UserRolesTable;
  otp_requests: OtpRequestsTable;
  sessions: SessionsTable;
  governorates: GovernoratesTable;
  specialties: SpecialtiesTable;
  patients: PatientsTable;
  patient_managers: PatientManagersTable;
  audit_logs: AuditLogsTable;
}

export type User = Selectable<UsersTable>;
export type Patient = Selectable<PatientsTable>;
export type NewAuditLog = Insertable<AuditLogsTable>;
