# Build & Release Runbook

## Current runtime

- The API and authentication use Neon Functions and Neon Auth. The API entry point is `src/api.ts`, declared in `neon.ts`.
- PostgreSQL schema is maintained in `src/db/schema.sql`; the migration command applies it using `DATABASE_URL`.
- Firebase Hosting serves static files only: the landing pages at `/` and the Flutter web app at `/app/`.
- Paystack and LiveKit are optional integrations. Paid checkout and meeting-token routes require their server-side environment variables.

The Firebase Functions, Firebase Auth, and Data Connect commands in older design notes do not describe the active runtime.

## 1. Configure environment

Copy `.env.example` to `.env.local` for local work and fill in the values required by the features being tested. Do not commit `.env.local` or place server secrets in Flutter `--dart-define` values.

Configure these values for the Neon API function in Neon, not in the client:

- Required: `DATABASE_URL`, `NEON_AUTH_BASE_URL`; configure `NEON_AUTH_JWKS_URL`, `NEON_AUTH_ISSUER`, and `NEON_AUTH_AUDIENCE` when required by the Neon Auth project.
- Paid plans: `PAYSTACK_SECRET_KEY`, `PAYSTACK_CALLBACK_URL`.
- Meetings: `LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET`.
- Optional integrations: Neon Realtime, S3-compatible object storage, `ALLOWED_ORIGINS`, and platform-admin allowlists as needed.

The Paystack callback must be a public return URL appropriate for the deployed client. Payment completion is verified by the API; do not treat a browser redirect as proof of payment.

## 2. Quality gates

From the project root:

```bash
npm ci
npm run build
npm test
```

For the Flutter app:

```bash
cd app
flutter pub get
flutter analyze
flutter test
```

Android builds need a supported Android toolchain and JDK 17 or newer. The Flutter app and backend tests do not require Firebase emulators.

## 3. Database and API deployment

1. Back up the target Neon branch and review `src/db/schema.sql`.
2. Apply the schema using the direct/unpooled database connection:
   ```bash
   npm run db:migrate
   ```
   `DATABASE_URL` must be set in `.env.local` or the deployment environment. Run this against a non-production branch first.
3. Confirm required server-side function environment variables are configured.
4. Link the Neon project and deploy the configuration and API function declared in `neon.ts`:
   ```bash
   neon deploy
   ```
   Review the target project/branch and any proposed changes before applying them.

## 4. Flutter and static hosting

Build the web client with the deployed Neon Function's public API base URL:

```bash
cd app
flutter build web --release --base-href=/app/ \
  --dart-define=NEON_API_BASE_URL=https://<deployed-api-host>
cd ..
npm run hosting:stage
firebase deploy --only hosting --project church-manager-e5ec1
```

The staging script copies the built Flutter web bundle and the landing pages to `public/`. Firebase Hosting has no API rewrite; the web client must use the public Neon API URL, and its origin must be allowed by `ALLOWED_ORIGINS`.

For Android or iOS, pass the same API URL to the release build:

```bash
cd app
flutter build appbundle --release \
  --dart-define=NEON_API_BASE_URL=https://<deployed-api-host>
flutter build ipa --release \
  --dart-define=NEON_API_BASE_URL=https://<deployed-api-host>
```

## 5. Post-deployment checks

1. Request `https://<deployed-api-host>/health`; verify `ok: true` and expected configured-service flags.
2. Verify `/`, `/plans`, `/app`, and `/app/` load from Hosting.
3. In staging, verify sign-in, session restoration, invitation acceptance, tenant setup, and daily-checklist gating.
4. For paid plans, complete a Paystack sandbox transaction and verify it through the API. Confirm invalid signatures and mismatched transaction details are rejected.
5. Verify meeting-token routes remain unavailable when LiveKit is not configured and work only after valid server configuration.
