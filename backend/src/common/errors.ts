import { HttpException, HttpStatus } from '@nestjs/common';

/**
 * Every API error carries a stable English code (for the apps' logic)
 * and an Arabic message (safe to show to the person as-is).
 */
export class ApiError extends HttpException {
  constructor(status: HttpStatus, code: string, messageAr: string, details?: Record<string, unknown>) {
    super({ statusCode: status, code, message: messageAr, ...(details ? { details } : {}) }, status);
  }
}
