# SmartMeet — Flutter Mobile App

Mobile client (iOS/Android) for the SmartMeet live video collaboration platform, built with
Flutter, `flutter_webrtc`, `socket_io_client`, Riverpod, and `go_router`.

## Getting started

```bash
cp .env.example .env      # then edit .env to point at your backend
flutter pub get
flutter run
```

The Flutter SDK was not available in the environment this app was authored in, so `flutter pub
get` / `flutter analyze` / `flutter test` have not been run against it — review the code before
first run, and treat `flutter create .` (to generate the native `android/`/`ios/` platform
folders, which are intentionally not part of this Dart-only source tree) as the first step in any
real checkout.

## Architecture

Each feature under `lib/features/<feature>/` follows a clean-architecture split:

- `presentation/` — screens, widgets, and Riverpod providers (`StateNotifier` + state classes).
- `data/` — repositories that translate between `ApiService`/`SocketService` and domain models.
- `domain/` — plain Dart model classes with `fromJson` factories matching the backend contract.

Cross-cutting services live in `lib/services/` (WebRTC, Socket.IO, REST, storage, analytics,
reconnection) and `lib/core/` (theme, network primitives, error types, utilities). Dependency
injection is done via Riverpod providers in `lib/core/providers/service_providers.dart`.

## Key flows

- **Auth**: `POST /auth/register` and `POST /auth/login` return a JWT access token + refresh
  token pair, persisted via `StorageService`. `ApiService` retries once on a 401 after refreshing.
- **Rooms**: `HomeScreen` lists/creates rooms (public/private/password), then pushes into
  `CallSetupScreen` for permission checks and a camera/mic preview before joining.
- **Calls**: `call_provider.dart` joins the room over REST, connects `SocketService`, acquires
  local media via `WebRTCService`, and negotiates a full-mesh set of `RTCPeerConnection`s (one per
  remote participant), matching the socket event contract in the top-level project spec.
- **Reconnection**: `ConnectionService` retries socket connectivity with exponential backoff
  (`RECONNECTION_ATTEMPTS` / `RECONNECTION_DELAY_MS` from `.env`) and reacts to network-type
  changes reported by `connectivity_plus`.
- **Deep links**: `smartmeet://room/<roomId>` is expected to be normalized by the platform layer
  into the `/room/:roomId` route, which redirects straight into `CallSetupScreen`.

## Known gaps / follow-ups

Every major file includes an `⚡ IMPROVEMENT SUGGESTIONS` comment block; the highest-priority ones
are around adaptive bitrate on poor connections, moving off a full-mesh WebRTC topology as room
sizes grow, and hardening token storage. See those comments for details before treating this as
production-ready.
