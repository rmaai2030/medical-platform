import { createDb, migrateDown, migrateToLatest } from './connection';

/** Usage: npm run migrate  |  npm run migrate:down */
async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error('DATABASE_URL is not set');
  const direction = process.argv[2] ?? 'latest';
  const db = createDb(url);
  try {
    const applied = direction === 'down' ? await migrateDown(db) : await migrateToLatest(db);
    console.log(applied.length ? `Applied (${direction}): ${applied.join(', ')}` : 'Nothing to migrate.');
  } finally {
    await db.destroy();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
