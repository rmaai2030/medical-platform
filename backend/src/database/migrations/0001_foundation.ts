import { Kysely, sql } from 'kysely';

/**
 * Phase 0 foundation: accounts, OTP login, sessions, roles,
 * patient profiles, reference lists and an append-only audit log.
 */
export async function up(db: Kysely<any>): Promise<void> {
  await db.schema
    .createTable('users')
    .addColumn('id', 'uuid', (c) => c.primaryKey().defaultTo(sql`gen_random_uuid()`))
    .addColumn('phone', 'varchar(16)', (c) => c.notNull().unique())
    .addColumn('status', 'varchar(16)', (c) =>
      c.notNull().defaultTo('active').check(sql`status in ('active', 'suspended')`),
    )
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .addColumn('last_login_at', 'timestamptz')
    .execute();

  await db.schema
    .createTable('user_roles')
    .addColumn('user_id', 'uuid', (c) => c.notNull().references('users.id').onDelete('cascade'))
    .addColumn('role', 'varchar(32)', (c) =>
      c
        .notNull()
        .check(sql`role in ('patient', 'doctor', 'org_owner', 'org_staff', 'platform_admin', 'super_admin')`),
    )
    .addColumn('organization_id', 'uuid')
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .execute();
  // A user holds each role once per organization (or once with no organization).
  await sql`create unique index user_roles_unique on user_roles (user_id, role, coalesce(organization_id, '00000000-0000-0000-0000-000000000000'::uuid))`.execute(db);

  await db.schema
    .createTable('otp_requests')
    .addColumn('id', 'uuid', (c) => c.primaryKey().defaultTo(sql`gen_random_uuid()`))
    .addColumn('phone', 'varchar(16)', (c) => c.notNull())
    .addColumn('code_hash', 'varchar(128)', (c) => c.notNull())
    .addColumn('expires_at', 'timestamptz', (c) => c.notNull())
    .addColumn('attempts', 'integer', (c) => c.notNull().defaultTo(0))
    .addColumn('consumed_at', 'timestamptz')
    .addColumn('ip', 'varchar(64)')
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .execute();
  await db.schema.createIndex('otp_requests_phone_created').on('otp_requests').columns(['phone', 'created_at']).execute();

  await db.schema
    .createTable('sessions')
    .addColumn('id', 'uuid', (c) => c.primaryKey().defaultTo(sql`gen_random_uuid()`))
    .addColumn('user_id', 'uuid', (c) => c.notNull().references('users.id').onDelete('cascade'))
    .addColumn('refresh_token_hash', 'varchar(128)', (c) => c.notNull().unique())
    .addColumn('device_label', 'varchar(120)')
    .addColumn('expires_at', 'timestamptz', (c) => c.notNull())
    .addColumn('revoked_at', 'timestamptz')
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .addColumn('last_used_at', 'timestamptz')
    .execute();
  await db.schema.createIndex('sessions_user').on('sessions').column('user_id').execute();

  await db.schema
    .createTable('governorates')
    .addColumn('id', 'integer', (c) => c.primaryKey())
    .addColumn('name_ar', 'varchar(64)', (c) => c.notNull().unique())
    .addColumn('name_en', 'varchar(64)', (c) => c.notNull().unique())
    .execute();

  await db.schema
    .createTable('specialties')
    .addColumn('id', 'serial', (c) => c.primaryKey())
    .addColumn('name_ar', 'varchar(96)', (c) => c.notNull().unique())
    .addColumn('name_en', 'varchar(96)', (c) => c.notNull().unique())
    .execute();

  await db.schema
    .createTable('patients')
    .addColumn('id', 'uuid', (c) => c.primaryKey().defaultTo(sql`gen_random_uuid()`))
    .addColumn('patient_code', 'varchar(16)', (c) => c.notNull().unique())
    .addColumn('full_name', 'varchar(160)', (c) => c.notNull())
    .addColumn('birth_date', 'date', (c) => c.notNull())
    .addColumn('gender', 'varchar(8)', (c) => c.notNull().check(sql`gender in ('male', 'female')`))
    .addColumn('governorate_id', 'integer', (c) => c.references('governorates.id'))
    .addColumn('created_by', 'uuid', (c) => c.notNull().references('users.id'))
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .addColumn('updated_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .execute();

  await db.schema
    .createTable('patient_managers')
    .addColumn('patient_id', 'uuid', (c) => c.notNull().references('patients.id').onDelete('cascade'))
    .addColumn('user_id', 'uuid', (c) => c.notNull().references('users.id').onDelete('cascade'))
    .addColumn('relation', 'varchar(16)', (c) =>
      c.notNull().check(sql`relation in ('self', 'parent', 'child', 'spouse', 'guardian', 'other')`),
    )
    .addColumn('can_consent', 'boolean', (c) => c.notNull().defaultTo(true))
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .addPrimaryKeyConstraint('patient_managers_pk', ['patient_id', 'user_id'])
    .execute();
  // Each account has at most one "self" profile.
  await sql`create unique index patient_managers_one_self on patient_managers (user_id) where relation = 'self'`.execute(db);

  await db.schema
    .createTable('audit_logs')
    .addColumn('id', 'bigserial', (c) => c.primaryKey())
    .addColumn('actor_user_id', 'uuid')
    .addColumn('action', 'varchar(120)', (c) => c.notNull())
    .addColumn('resource_type', 'varchar(64)')
    .addColumn('resource_id', 'varchar(64)')
    .addColumn('patient_id', 'uuid')
    .addColumn('ip', 'varchar(64)')
    .addColumn('status_code', 'integer')
    .addColumn('metadata', 'jsonb', (c) => c.notNull().defaultTo(sql`'{}'::jsonb`))
    .addColumn('created_at', 'timestamptz', (c) => c.notNull().defaultTo(sql`now()`))
    .execute();
  await db.schema.createIndex('audit_logs_patient').on('audit_logs').columns(['patient_id', 'created_at']).execute();
  await db.schema.createIndex('audit_logs_actor').on('audit_logs').columns(['actor_user_id', 'created_at']).execute();

  // The audit log is append-only: the database itself refuses edits and deletes.
  await sql`
    create function audit_logs_block_changes() returns trigger language plpgsql as $$
    begin
      raise exception 'audit_logs is append-only';
    end;
    $$`.execute(db);
  await sql`
    create trigger audit_logs_no_update_delete
    before update or delete on audit_logs
    for each row execute function audit_logs_block_changes()`.execute(db);
  await sql`
    create trigger audit_logs_no_truncate
    before truncate on audit_logs
    for each statement execute function audit_logs_block_changes()`.execute(db);
}

export async function down(db: Kysely<any>): Promise<void> {
  await db.schema.dropTable('audit_logs').execute();
  await sql`drop function if exists audit_logs_block_changes()`.execute(db);
  await db.schema.dropTable('patient_managers').execute();
  await db.schema.dropTable('patients').execute();
  await db.schema.dropTable('specialties').execute();
  await db.schema.dropTable('governorates').execute();
  await db.schema.dropTable('sessions').execute();
  await db.schema.dropTable('otp_requests').execute();
  await db.schema.dropTable('user_roles').execute();
  await db.schema.dropTable('users').execute();
}
