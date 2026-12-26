# GhalyWorld Church Manager Flutter app

The Flutter client uses the Neon API. See [`../docs/release-runbook.md`](../docs/release-runbook.md) for deployment steps and environment configuration.

## Local development

```bash
flutter pub get
flutter analyze
flutter test
```

In another terminal, run the API from the repository root with `npm run dev`. Point the app at that API when launching it:

```bash
flutter run --dart-define=NEON_API_BASE_URL=http://127.0.0.1:8787
```

Do not pass server secrets through `--dart-define`; only public client configuration such as the API URL belongs in the Flutter build.

## Web build

```bash
flutter build web --release --base-href=/app/ \
  --dart-define=NEON_API_BASE_URL=https://<deployed-api-host>
```

The repository root's `npm run hosting:stage` copies the built bundle into Firebase Hosting's static directory. Hosting serves static assets only; API requests go directly to Neon.

Android builds require JDK 17 or newer and the Android SDK. Set `JAVA_HOME` to the JDK bundled with Android Studio or another supported JDK.
