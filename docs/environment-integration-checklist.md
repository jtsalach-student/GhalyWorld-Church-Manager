# Environment & Integration Checklist

The active runtime is Neon Auth, Neon PostgreSQL, and a Neon Function API. Firebase is used only for static Hosting. Older Firebase Auth, Cloud Functions, Data Connect, Cloud SQL, FCM, and Firebase Storage plans elsewhere in the docs are not active deployment instructions.

| Component | Local development | Production configuration | Status |
|---|---|---|---|
| Authentication | Run the API locally and use a Neon Auth development project or mocked API responses in tests. | Configure Neon Auth and its issuer/JWKS settings for the Neon API function. | Implemented; live credentials and sign-in flows require deployment validation. |
| PostgreSQL | Neon branch; set `DATABASE_URL` and run `npm run db:migrate`. | Neon production branch with backups enabled; apply reviewed schema changes before API rollout. | Implemented; production migration and restore drill remain to be verified. |
| API | `npm run dev` starts the local Hono API on `127.0.0.1:8787`. | Deploy the function declared in `neon.ts`; configure function secrets and `ALLOWED_ORIGINS`. | Implemented; production function deployment is environment-dependent. |
| Static web hosting | Build Flutter web and stage with `npm run hosting:stage`. | Firebase Hosting serves `landing/` and the Flutter bundle under `/app/`; API traffic goes directly to Neon. | Static hosting only; there is no Firebase API rewrite. |
| Payments | Use injected test responses; no real checkout is needed for unit tests. | Set `PAYSTACK_SECRET_KEY` and a public `PAYSTACK_CALLBACK_URL` on the server. | Server-priced Paystack checkout, transaction verification, and signed webhook support are implemented; live sandbox/production transactions remain unverified. |
| Meetings | Without LiveKit variables, token creation stays unavailable. | Set `LIVEKIT_URL`, `LIVEKIT_API_KEY`, and `LIVEKIT_API_SECRET` on the server. | Token issuance and signed meeting webhooks are implemented; remote moderation and live connectivity are unavailable/unverified. |
| Text conversations | Exercise API routes with test data. | Neon PostgreSQL and authenticated tenant membership are required. | Text messages persist; attachment messages are intentionally unavailable until authenticated upload support is integrated. |
| Reports | Run backend unit tests and use a seeded PostgreSQL branch for query validation. | Use the Neon database with report permissions and tenant/branch scope. | REP-01–05, REP-07–09, REP-12, and REP-13 are implemented. REP-06, REP-10, and REP-11 return an explicit unavailable response because their source data is not collected. CSV is the supported export. |
| Local offline data | Flutter Drift database; cached payloads are encrypted with a key stored in secure storage. | Platform secure storage must be available; backups must not export unencrypted payloads. | Implemented; platform-specific release validation and legacy database migration testing remain. |
| Android / iOS | Flutter test/analyze; platform toolchains for builds. | Release signing keys and store accounts are managed outside source control. | Builds and signing require developer-owned platform configuration. |

## Required configuration checklist

- [ ] Neon project and Auth provider configured.
- [ ] Reviewed schema applied to the intended Neon branch.
- [ ] API function deployed and `/health` confirms PostgreSQL connectivity.
- [ ] `ALLOWED_ORIGINS` includes the exact deployed web origin.
- [ ] Paystack secrets and callback URL configured before enabling paid plans.
- [ ] LiveKit secrets configured only if online/hybrid meetings are enabled.
- [ ] Flutter web built with `NEON_API_BASE_URL` pointing to the deployed API.
- [ ] Static Hosting smoke tests pass for `/`, `/plans`, `/app`, and `/app/`.
- [ ] Production backup and restore procedure tested against a disposable branch.
