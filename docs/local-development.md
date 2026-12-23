# Local Android Emulator Development

The current Docker Compose stack publishes the Laravel API through Nginx on
host port `8000` and Reverb on host port `8081`. The container ports are `80`
and `8080`, respectively. Both published ports bind to host loopback.

Use the Android Emulator's host alias rather than `localhost`:

| Service | Emulator URL | Docker host mapping |
|---|---|---|
| Laravel API | `http://10.0.2.2:8000/api` | `127.0.0.1:8000 -> nginx:80` |
| Reverb WebSocket | `ws://10.0.2.2:8081/app/{REVERB_APP_KEY}` | `127.0.0.1:8081 -> reverb:8080` |

The API base includes `/api`; the app appends route paths such as `auth/login`.
The WebSocket uses Laravel Reverb's Pusher-compatible protocol (protocol 7),
the local `REVERB_APP_KEY`, and the `/app/{key}` path. It does not use an
external Pusher service. Docker configures `BROADCAST_CONNECTION=reverb`,
Reverb on `reverb:8080`, and plain HTTP internally. For local Android debug,
the app connects to Reverb over `ws` without TLS. The client key is read from
the root Laravel `.env` when launching; the app secret is never passed to the
mobile app.

The current Reverb allowed-origin list accepts `localhost` and `127.0.0.1`.
The Android debug launch therefore sends `Origin: http://localhost` for the
WebSocket handshake. This is a debug compile-time setting; normal builds do not
set the override. Do not add a wildcard origin or change production networking
to enable local development.

## Start the services

From the repository root, start the already-configured local Docker services:

```powershell
docker compose up -d
docker compose ps
```

Confirm the Nginx and Reverb port mappings are `127.0.0.1:8000->80/tcp` and
`127.0.0.1:8081->8080/tcp`. If the ports have been overridden in `.env`, the launcher reads
`APP_FORWARD_PORT` (default `8000`) and `REVERB_FORWARD_PORT` (default `8080`);
keep those values consistent with the running Compose mappings.

For the currently running stack, `APP_FORWARD_PORT` is unset and therefore
defaults to `8000`; `.env` provides `REVERB_FORWARD_PORT=8081` and
`REVERB_APP_KEY`. The launcher supplies these effective Flutter debug values
without exposing the app secret:

```text
API_BASE_URL=http://10.0.2.2:8000/api
REVERB_HOST=10.0.2.2
REVERB_PORT=8081
REVERB_SCHEME=http
REVERB_ORIGIN=http://localhost
REVERB_APP_KEY=<value read locally from .env>
```

## Run Flutter on the emulator

With an Android emulator running and the repository's root `.env` present, run
from the app folder:

```powershell
.\run-local-debug.ps1
```

The script reads only `REVERB_APP_KEY` and the published port values from the
root `.env`, then starts Flutter in debug mode with the emulator API and
WebSocket addresses. To select a different running emulator:

```powershell
.\run-local-debug.ps1 -DeviceId emulator-5556
```

For manual launches, pass these equivalent Dart defines and obtain the
`REVERB_APP_KEY` value locally from the Laravel `.env`:

```powershell
flutter run -d emulator-5554 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000/api `
  --dart-define=REVERB_HOST=10.0.2.2 `
  --dart-define=REVERB_PORT=8081 `
  --dart-define=REVERB_SCHEME=http `
  --dart-define=REVERB_ORIGIN=http://localhost `
  --dart-define=REVERB_APP_KEY=<local-REVERB_APP_KEY>
```

## Android network permissions

The main manifest declares Internet, fine/coarse/background location, foreground
location service, and notification permissions. Cleartext traffic is enabled
only by `android/app/src/debug/AndroidManifest.xml`, which is necessary for the
local HTTP API and `ws` development connection. The main manifest does not
enable cleartext, so this debug exception does not weaken release builds.

The emulator must grant location and notification permissions before those
flows can be tested. Background location additionally requires the platform's
Always/Allow all the time permission.

## Backend contract used by the app

- Login: `POST /api/auth/login` with `email` and `password`; the API returns a
  Sanctum bearer token.
- Profile: `GET /api/driver/me`.
- Trips and deliveries: `GET /api/driver/trips`,
  `GET /api/driver/trips/active`, `GET /api/driver/deliveries`,
  `GET /api/driver/trips/{trip}`,
  `GET /api/driver/deliveries/{delivery}`, and
  `PATCH /api/driver/deliveries/{delivery}/status`.
- Location: `POST /api/driver/location`, at most once per minute while an
  eligible trip is active.
- Private notifications: the app connects to Reverb at
  `/app/{REVERB_APP_KEY}` and authorizes `private-users.{userId}.notifications`
  with `POST /api/broadcasting/auth` using the bearer token. The known event is
  `operational.notification.created`.

The app applies delivery and trip changes only after the corresponding API call
returns successfully; failed requests are shown as errors and are not treated
as completed actions.

Directly assigned deliveries that are not stops on a planned or active trip are
shown separately on the driver home and trips screens. Notification labels and
messages are displayed in Arabic in the Flutter app based on the notification
type returned by the API.

## Emulator test checklist

1. Start Docker and launch the app with `.\run-local-debug.ps1`.
2. Log in using an active driver account. Confirm the profile and branch, trip
   list, active trip, and notification unread count load from the API.
3. Open an active trip with multiple stops. Verify every stop and delivery is
   listed, open more than one delivery, and check the returned order/item
   details.
4. On an eligible test delivery, perform the supported status/stop action.
   Confirm the UI changes only after the successful API response; also test a
   rejected request or lost connection and confirm the state is not shown as
   successful.
5. Grant the emulator location permissions, start an eligible trip, and
   confirm a `POST /api/driver/location` succeeds. Do not test location updates
   against an unassigned delivery or inactive trip.
6. Confirm the Reverb connection indicator becomes connected and the private
   channel subscription succeeds. Generate an authorized notification and
   verify its event refreshes notifications and unread count.
7. Recheck Docker logs and API responses if a test fails. Do not count a
   launcher, socket connect, or UI state as proof that an authenticated
   workflow succeeded.

## Current verification status

Verified against the local Docker stack and Android Emulator `emulator-5554`:

- Docker publishes Nginx on host port `8000` and Reverb on `8081`.
- The Android emulator reached the API through `10.0.2.2:8000`; the app
  successfully logged in and loaded the driver profile, trips, active trip,
  delivery details, and notification unread count.
- Active trip `#4` returned three stops/orders (`#DEMO-CAI-002`,
  `#DEMO-CAI-004`, and `#DEMO-CAI-005`).
- A status action on demo delivery `#DEMO-CAI-002` returned HTTP `200`; the app
  then reloaded operational data and displayed the returned `PICKED_UP` state.
  The success path was verified; a rejected status action was not tested.
- Unauthenticated JSON requests to `/api/auth/me`, `/api/driver/me`, and
  `/api/driver/trips/active` return HTTP `401`; an empty JSON login request
  returns HTTP `422` with required-field validation errors.
- A local Reverb protocol check verified the configured key, Pusher protocol 7,
  non-TLS `ws`, accepted `Origin: http://localhost`, private-channel
  authorization, and successful subscription to
  `private-users.{userId}.notifications`. No notification event was generated
  for that protocol check.
- The Flutter app connected to Reverb at `10.0.2.2:8081` and its authenticated
  `POST /api/broadcasting/auth` returned HTTP `200`. The app's prior attempt
  used port `443`; `REVERB_PORT` is now parsed from its compile-time string
  define so the configured `8081` is honored. A newly generated notification
  event was not observed, so end-to-end event delivery is not verified.
- The emulator had Internet and fine/coarse/background location permissions
  granted. A ready handshake now ensures the background isolate receives the
  trip-start event only after it has registered its listeners; Android uses
  `LocationManager` for current-position lookup in the background isolate.
  With the emulator location set, `POST /api/driver/location` returned HTTP
  `202` and the app reported the update succeeded.
- The Flutter client is configured for the local Docker Reverb service; the
  launcher does not use an external Pusher endpoint.
- `flutter analyze` completed with no issues reported. `flutter test` passed
  all three tests.
  `flutter build apk --debug` completed successfully.
- Cleartext traffic is enabled only in the debug manifest; the main manifest
  does not enable it.

Manual follow-up still required: verify a rejected delivery action leaves the
UI unchanged, and generate an authorized notification to verify that the
Flutter app receives and handles the Reverb event.
