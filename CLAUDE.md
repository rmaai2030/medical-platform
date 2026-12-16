# Rules for this repository

Integrated healthcare platform for Egypt: patients, doctors, pharmacies, labs and radiology centers around one medical record. The full design is in `docs/`.

## Non-negotiable

- **No real patient data, ever.** Development and tests use invented people only. Demo phone numbers use the `0100000xxxx` range.
- **No secrets in code.** Keys, passwords and tokens come from environment variables. `.env` is never committed; `.env.example` holds placeholders only.
- **Every route is closed by default.** A route that needs no login must say so with `@Public()`.
- **Every access by a logged-in user is audited** by `AuditInterceptor` before the response is sent. Handlers that touch a patient set `req.audit = { patientId, ... }`.
- **`audit_logs` is append-only.** The database refuses UPDATE, DELETE and TRUNCATE on it. Never weaken this.
- **A doctor sees a patient's record only through consent or a direct relation** (their appointment, their prescription). Never grant access from the role alone.
- **Medical records are never hard-deleted.** Use a `deleted_at` column.
- Never put OTP codes, tokens or medical content in logs or in `audit_logs.metadata`. Mask phone numbers with `maskPhone()`.

## Conventions

- Backend: NestJS 11 + Kysely 0.28 (SQL query builder) + PostgreSQL 16. Kysely is pinned to 0.28 because 0.29 ships ESM only.
- Migrations live in `backend/src/database/migrations/`, are numbered (`0003_...`) and must be registered in `migrations/index.ts`. Never edit a migration that has been pushed; add a new one.
- API paths are under `/api/v1`. Errors are `{ statusCode, code, message, details? }`: `code` is a stable English identifier, `message` is Arabic and safe to show to the person.
- Arabic (RTL) is the primary language of every screen and message; English comes later.
- Each phase ends only when its tests pass. Add tests with every feature: unit tests next to the code (`*.spec.ts`), API tests in `backend/test/*.e2e-spec.ts`.

## Commands (from `backend/`)

```bash
npm run migrate     # apply migrations to DATABASE_URL
npm run seed        # demo data (refuses to run in production)
npm run dev         # API with reload on http://localhost:3000, docs at /docs
npm test            # all tests; wipes TEST_DATABASE_URL first
npm run typecheck
```
