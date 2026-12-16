import { Global, Inject, Injectable, Module, OnApplicationShutdown } from '@nestjs/common';
import type { Kysely } from 'kysely';
import { APP_ENV, AppEnv } from '../config/env';
import { createDb } from './connection';
import type { Database } from './types';

export const DB = Symbol('DB');

@Injectable()
class DbShutdown implements OnApplicationShutdown {
  constructor(@Inject(DB) private readonly db: Kysely<Database>) {}
  async onApplicationShutdown() {
    await this.db.destroy();
  }
}

@Global()
@Module({
  providers: [
    {
      provide: DB,
      inject: [APP_ENV],
      useFactory: (env: AppEnv) => createDb(env.databaseUrl),
    },
    DbShutdown,
  ],
  exports: [DB],
})
export class DatabaseModule {}
