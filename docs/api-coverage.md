# Delivery Driver App API Coverage

This audit is based on the Laravel routes, requests, resources, policies, and
actions in the current repository. The API is mounted under `/api`; authenticated
routes use `auth:sanctum`. The app uses the bearer token returned by the login
endpoint. “Connected” means the client workflow is implemented against this
contract; it does not mean it has been exercised against a deployed API.

## Driver app endpoints

| Feature | Method | Endpoint | Authentication / authorization | Request | Response and app use | Status |
|---|---|---|---|---|---|---|
| Login | POST | `/api/auth/login` | Public; throttled to 5 requests/minute per email and IP | `email`, `password` | `token`, `user`; login screen. The endpoint accepts email, not phone. | Connected |
| Logout | POST | `/api/auth/logout` | Sanctum; revokes current token | None | `{message}`; profile screen. | Connected |
| Current account | GET | `/api/auth/me` | Sanctum | None | User resource; used for authenticated account checks where needed. | Available |
| Driver profile | GET | `/api/driver/me` | Sanctum; requires active user and active driver relationship | None | Driver resource with `id`, `user_id`, name, email, type, phone, availability status, and branches; home/profile. | Connected |
| My trips | GET | `/api/driver/trips` | Sanctum; only trips belonging to the authenticated driver | Laravel `page`; controller uses `paginate(50)` | Paginated trip resources with trip status, stop sequence, delivery/customer summaries, and history; trips/history. | Connected |
| Active trip | GET | `/api/driver/trips/active` | Sanctum; only the authenticated driver's planned/in-progress trip | None | A trip resource; 404 when no planned/in-progress trip exists; home. | Connected |
| Trip detail | GET | `/api/driver/trips/{trip}` | Sanctum; controller returns 404 unless trip belongs to driver | Trip ID | Trip resource with loaded stops and delivery items; trip detail. | Connected |
| Driver deliveries | GET | `/api/driver/deliveries` | Sanctum; only driver's `ASSIGNED`, `PICKED_UP`, and `ON_THE_WAY` deliveries | Laravel `page`; controller uses `paginate(50)` | Paginated delivery resources; delivery list/detail refresh. | Connected |
| Delivery detail | GET | `/api/driver/deliveries/{delivery}` | Sanctum; only assigned driver, otherwise 404 | Delivery ID | Delivery resource includes order number, customer name/phone/address/notes, item names/quantities/modifiers, and status history; order detail. | Connected |
| Update delivery status | PATCH | `/api/driver/deliveries/{delivery}/status` | Sanctum; active driver must own delivery | `status` in `PICKED_UP`, `ON_THE_WAY`, `DELIVERED`, `FAILED`; `reason` required for `FAILED` | Updated delivery resource. State changes are displayed only after the response. | Connected |
| Complete trip stop | POST | `/api/driver/trips/{trip}/stops/{stop}/complete` | Sanctum; active driver must own trip and stop; trip must be `IN_PROGRESS` | No body | Updated trip resource; server marks stop completed and transitions eligible delivery to `DELIVERED`. | Connected |
| Driver location | POST | `/api/driver/location` | Sanctum; active user/driver; rate limited to 30 requests/minute | `latitude`, `longitude`, optional `accuracy`, `recorded_at`, and exactly one of `delivery_id` / `delivery_trip_id` | `{message}` with 202; send only for an active in-progress trip, at most once per minute. | Connected; background service configured, not device-verified |
| Notifications | GET | `/api/notifications` | Sanctum; server applies user visibility | Optional `unread`, `per_page` (1–100), and `page` | Paginated notification resources; notifications screen. | Connected |
| Unread notification count | GET | `/api/notifications/unread-count` | Sanctum; server applies user visibility | None | `{data:{count}}`; navigation badge. | Connected |
| Mark notification read | PATCH | `/api/notifications/{notification}/read` | Sanctum; notification must be visible to user | None | Updated notification resource. | Connected |
| Mark all notifications read | PATCH | `/api/notifications/read-all` | Sanctum; server applies user visibility | None | `{data:{updated_count}}`. | Connected |
| Change password | PUT | `/api/auth/password` | Sanctum | `current_password`, `password`, `password_confirmation`; new password must be at least 8 characters with mixed case and numbers | `{message}`; profile screen. The server revokes all user tokens, so the app clears the local session afterward. | Connected |
| Record cash collection | POST | `/api/driver/deliveries/{delivery}/cash-collections` | Sanctum; active driver must own delivery; action validates delivery/payment eligibility | `amount`; `Idempotency-Key` header | Cash collection resource. There is no driver read/list endpoint for a cash balance or settlement history, and delivery resource does not expose a COD amount/payment status. | Not connected; insufficient read data |

## Reverb

| Feature | Method | Endpoint / channel | Authorization / payload | Mobile use | Status |
|---|---|---|---|---|---|
| Private channel auth | POST | `/api/broadcasting/auth` | Sanctum; body contains `socket_id` and `channel_name`; `users.{userId}.notifications` is restricted to that active user's own ID | Authenticates subscription using the current bearer token. | Connected |
| New operational notification | WebSocket event | `operational.notification.created` on `private-users.{userId}.notifications` | Payload contains notification ID, type, title, message, branch ID, entity, read state, and creation time. | Refresh the API-backed notification list/count. | Connected |
| Trip/delivery realtime events | WebSocket | `DeliveryTripUpdated`, `DeliveryStatusChanged` | These domain events do not implement `ShouldBroadcast` and have no driver-private channel in the current backend. | The app refreshes trips and deliveries through the API on launch, manual refresh, and relevant notification events. | Unsupported by current broadcast implementation |
| Driver GPS broadcast | WebSocket event | `tracking.driver-location.updated` to active customer tracking private channels | Broadcast channel list is built from active, unexpired customer tracking links for picked-up/on-the-way deliveries. No driver-owned trip channel is present. | The app posts location to the API; it does not subscribe to customer tracking channels. | Backend event is customer-facing |

## Dashboard-only APIs not used by the driver app

| Feature | Method / endpoint | Why the driver app does not use it |
|---|---|---|
| Start/complete/cancel trip | `POST /api/delivery-trips/{trip}/start`, `/complete`, `/cancel` | The request authorizes through `DeliveryTripPolicy.manage`, which requires branch `delivery.assign` permission or central admin access. Drivers do not meet that policy. The mobile app does not call these endpoints. |
| Branch trip and delivery administration | `/api/branches/{branch}/delivery-trips`, `/api/branches/{branch}/deliveries`, and management actions | These are branch-scoped operations protected by management policies. |
| Driver settlement listings and finance | `/api/branches/{branch}/driver-settlements*`, `/api/branches/{branch}/finance/summary`, cash registers/shifts | The controller requires `viewFinance` / `manageFinance` branch authorization; no driver-self read endpoint exists. |
| Driver profile mutation | `PATCH /api/drivers/{driver}` | Protected by driver-management policy. The app reads the driver's profile but does not call this endpoint. |

## Customer Website / PWA and system APIs not used

Public menu/order/tracking endpoints are for customers. Tracking-link creation,
customer broadcast authorization, branch assignment, delivery assignment,
manual trip creation/reordering, and administrative order operations are not
driver workflows and are not called by the app.

## Verified backend constraints and unsupported UI data

- Login requires email and password. The supplied login design labels the first
  field as a phone number, but there is no phone-login API or phone-to-account
  lookup. The app uses email to preserve the actual backend contract.
- Delivery statuses are `PENDING`, `ASSIGNED`, `PICKED_UP`, `ON_THE_WAY`,
  `DELIVERED`, `FAILED`, and `CANCELLED`. The driver update request only accepts
  `PICKED_UP`, `ON_THE_WAY`, `DELIVERED`, and `FAILED`; failed deliveries require
  a reason. The UI does not create an "arrived" status.
- Trip statuses are `PLANNED`, `IN_PROGRESS`, `COMPLETED`, and `CANCELLED`.
  There is no driver-authorized start-trip or complete-trip API. The dispatcher
  must start/close trips; drivers can complete eligible stops for an
  `IN_PROGRESS` trip.
- The delivery response contains an address snapshot string but no destination
  latitude/longitude, route, distance, or ETA. External map search can use the
  address string, but route geometry and ETA are not available from this API.
- Delivery item summaries contain item name, quantity, and modifiers, not item
  prices. The driver-facing read response does not provide payment status or
  cash-on-delivery amount.
- GPS updates require an owned active delivery or owned `IN_PROGRESS` trip.
  Driver-location requests are limited to 30/minute; the app sends at most one
  update per minute during an active trip. Android uses a location foreground
  service; iOS uses a location stream and requires Always permission. Background
  behavior, battery impact, and relaunch behavior still require physical-device
  validation. The API does not expose a driver location-read endpoint or a
  driver-specific broadcast channel.
- No device push-token registration endpoint is present. In-app notifications
  use the private Reverb notification channel and the notifications API. They
  require an active network connection while the app is running.
- Settlement balances/history and dispatcher contact details are not returned
  by a driver-authorized API. Those design panels must not display sample
  financial values or fabricated contact information.

## Environment configuration

The app reads API and Reverb connection settings through Flutter compile-time
defines. Do not put credentials or production URLs in source control:

```powershell
flutter run --dart-define=API_BASE_URL=https://your-host.example/api `
  --dart-define=REVERB_HOST=your-reverb-host `
  --dart-define=REVERB_APP_KEY=your-public-app-key `
  --dart-define=REVERB_PORT=443 `
  --dart-define=REVERB_SCHEME=https
```

The Reverb app key is the public client key; the app secret is never included
in the mobile client.
