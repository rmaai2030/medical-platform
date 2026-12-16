import { DynamicModule, Global, Module } from '@nestjs/common';
import { APP_ENV, AppEnv, loadEnv } from './env';

@Global()
@Module({})
export class AppConfigModule {
  /** Pass an explicit env in tests; otherwise process.env is read and validated. */
  static forRoot(env?: AppEnv): DynamicModule {
    return {
      module: AppConfigModule,
      providers: [{ provide: APP_ENV, useValue: env ?? loadEnv() }],
      exports: [APP_ENV],
    };
  }
}
