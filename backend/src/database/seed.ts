import { createDb, migrateToLatest } from './connection';
import { generatePatientCode } from '../common/patient-code';

/**
 * Demo data for development ONLY. Every person here is invented.
 * Numbers use the 0100000xxxx range so they are obviously fake.
 * Log in as any of them with the OTP printed in the server log.
 */
const DEMO = [
  { phone: '+201000000001', role: 'patient', name: 'مريض تجريبي أول', birth: '1985-03-12', gender: 'male' },
  { phone: '+201000000002', role: 'patient', name: 'مريضة تجريبية ثانية', birth: '1992-11-02', gender: 'female' },
  { phone: '+201000000010', role: 'doctor', name: null, birth: null, gender: null },
  { phone: '+201000000020', role: 'org_owner', name: null, birth: null, gender: null },
  { phone: '+201000000090', role: 'platform_admin', name: null, birth: null, gender: null },
] as const;

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error('DATABASE_URL is not set');
  if (process.env.NODE_ENV === 'production') throw new Error('Refusing to seed demo data in production');

  const db = createDb(url);
  try {
    await migrateToLatest(db);
    for (const d of DEMO) {
      const user = await db
        .insertInto('users')
        .values({ phone: d.phone })
        .onConflict((oc) => oc.column('phone').doUpdateSet({ phone: d.phone }))
        .returning('id')
        .executeTakeFirstOrThrow();

      for (const role of new Set(['patient', d.role])) {
        const has = await db
          .selectFrom('user_roles')
          .select('role')
          .where('user_id', '=', user.id)
          .where('role', '=', role as any)
          .executeTakeFirst();
        if (!has) await db.insertInto('user_roles').values({ user_id: user.id, role: role as any, organization_id: null }).execute();
      }

      if (d.name) {
        const self = await db
          .selectFrom('patient_managers')
          .select('patient_id')
          .where('user_id', '=', user.id)
          .where('relation', '=', 'self')
          .executeTakeFirst();
        if (!self) {
          const p = await db
            .insertInto('patients')
            .values({
              patient_code: generatePatientCode(),
              full_name: d.name,
              birth_date: d.birth!,
              gender: d.gender!,
              governorate_id: 5,
              created_by: user.id,
              updated_at: new Date(),
            })
            .returning('id')
            .executeTakeFirstOrThrow();
          await db.insertInto('patient_managers').values({ patient_id: p.id, user_id: user.id, relation: 'self', can_consent: true }).execute();
        }
      }
      console.log(`seeded ${d.role.padEnd(15)} ${d.phone}`);
    }
  } finally {
    await db.destroy();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
