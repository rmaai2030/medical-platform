import { Global, Injectable, Logger, Module } from '@nestjs/common';
import { maskPhone } from '../common/phone';

export const SMS_SENDER = Symbol('SMS_SENDER');

export interface SmsSender {
  send(toE164: string, text: string): Promise<void>;
}

/**
 * Development/test sender: prints the message to the server log and keeps
 * the latest one per number in memory so automated tests can read the code.
 * It refuses to run in production (see config/env.ts).
 */
@Injectable()
export class ConsoleSmsSender implements SmsSender {
  private readonly logger = new Logger('SMS');
  private readonly outbox = new Map<string, string>();

  async send(toE164: string, text: string): Promise<void> {
    this.outbox.set(toE164, text);
    if (process.env.NODE_ENV !== 'test') {
      this.logger.log(`[dev SMS to ${maskPhone(toE164)}] ${text}`);
    }
  }

  lastMessageTo(toE164: string): string | undefined {
    return this.outbox.get(toE164);
  }
}

@Global()
@Module({
  providers: [ConsoleSmsSender, { provide: SMS_SENDER, useExisting: ConsoleSmsSender }],
  exports: [SMS_SENDER, ConsoleSmsSender],
})
export class SmsModule {}
