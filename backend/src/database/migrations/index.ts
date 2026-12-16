import type { Migration, MigrationProvider } from 'kysely';
import * as m0001 from './0001_foundation';
import * as m0002 from './0002_reference_data';

/**
 * Migrations are listed here explicitly so they run the same way from
 * the CLI, from tests and from the compiled build. Add new ones in order.
 */
const migrations: Record<string, Migration> = {
  '0001_foundation': m0001,
  '0002_reference_data': m0002,
};

export const migrationProvider: MigrationProvider = {
  getMigrations: async () => migrations,
};
