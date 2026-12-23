# Delivery Driver App

The Flutter app for delivery drivers connects to the Laravel API using
Sanctum bearer tokens. It supports driver sign-in, trips and deliveries,
location updates, and optional live notifications through Laravel Reverb.

## Requirements

- Flutter **3.50.3** (stable) and its bundled Dart SDK
- Java **17** and the Android SDK to build or run the Android app
- Access to a running Laravel API for sign-in and operational data

## Run locally

From this directory, install dependencies and provide the API base URL,
including `/api`:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-host.example/api
```

For an Android emulator connecting to a service on your computer, use
`10.0.2.2` instead of `localhost`. The repository includes a launcher for the
local Docker API and Reverb setup:

```powershell
.\run-local-debug.ps1
```

See [Local Android Emulator Development](docs/local-development.md) for
service setup, launcher options, and an emulator test checklist.

### Optional live notifications

Reverb notifications are enabled when both `REVERB_HOST` and
`REVERB_APP_KEY` are provided. Scheme, port, and origin are configurable:

```powershell
flutter run --dart-define=API_BASE_URL=https://your-host.example/api `
  --dart-define=REVERB_HOST=your-reverb-host `
  --dart-define=REVERB_APP_KEY=your-public-app-key `
  --dart-define=REVERB_PORT=443 `
  --dart-define=REVERB_SCHEME=https
```

`REVERB_SCHEME` defaults to `https`, `REVERB_PORT` defaults to `443`, and
`REVERB_ORIGIN` is optional. For local emulator values, use the launcher or
the local development guide.

Do not commit production URLs or credentials. The app uses the Reverb app key,
not the Reverb app secret. See [API coverage](docs/api-coverage.md) for the
supported driver workflows and backend limitations.

## Verify locally

Run the same formatting, analysis, test, and Android debug build checks used
by CI:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

The debug APK is written to
`build/app/outputs/flutter-apk/app-debug.apk`.

## Continuous integration

The [CI workflow](.github/workflows/ci.yml) runs on pushes and pull requests
targeting `main`, and can also be started manually from GitHub Actions. It
checks formatting, analyzes the Dart code, runs the Flutter tests, builds an
Android debug APK, and uploads that APK as a workflow artifact.
