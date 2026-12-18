# Delivery Driver App

The Flutter driver app lives in this folder and connects to the Laravel API
using Sanctum bearer tokens.

## Run locally

From this directory, fetch packages and provide the API base URL (including
`/api`) when launching:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-host.example/api
```

For Android emulators, use `10.0.2.2` to reach a service running on the host
machine instead of `localhost`. Reverb notifications can be enabled with the
public Reverb host, app key, port, and scheme defines:

```powershell
flutter run --dart-define=API_BASE_URL=https://your-host.example/api `
  --dart-define=REVERB_HOST=your-reverb-host `
  --dart-define=REVERB_APP_KEY=your-public-app-key `
  --dart-define=REVERB_PORT=443 `
  --dart-define=REVERB_SCHEME=https
```

Never put production URLs or credentials in source control. The app secret is
not used by the mobile client. See [API coverage](docs/api-coverage.md) for
supported driver workflows and backend limitations.

## Verify

```powershell
flutter analyze
flutter test
flutter build apk --debug
```
