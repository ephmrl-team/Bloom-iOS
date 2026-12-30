![Bloom iOS](docs/assets/banner.webp)

Bloom is an iPhone messenger with end-to-end encryption. An account is a 12-word
recovery phrase instead of a password, with Face ID for quick sign-in. Messages
and keys are handled by `BloomRoot` through the sibling
[`bloom-core`](https://github.com/ephmrl-team/bloom-core) package (`BloomCore`,
which also carries the `BloomRoot` Go SDK binary target). This repository holds
the app UI and iOS-specific code.

## What's in the app

- Onboarding and sign-in with Face ID or a recovery phrase.
- Chats with search, pagination, optimistic sending, replies and threads,
  forwarding, export, and a custom glass message menu (copy, reply, resend,
  forward, delete). The chat list supports pin, mute and delete through a
  context menu and swipe actions.
- Voice messages: record, trim and send Ogg Opus, waveform preview, in-bubble
  playback, and a mini player with playback speed and auto-next.
- User search and pending-chat creation.
- Settings for profile (camera/photo WebP avatars with cached ThumbHash
  placeholders, native photo picker and avatar deletion), the QR code page
  (live camera background, personal QR code, scanner), appearance, encryption
  keys and fingerprint, recovery phrase, cloud and local storage, server
  status, notifications, language, About/legal/contact, logout and account
  deletion.
- English and Russian localization in `Bloom/Localizable.xcstrings`.

The app target is **iPhone-only**.

## Requirements

- Xcode 26 or newer
- iOS 26 device for local runs and tests (the simulator is not used locally)
- Sibling checkout of [`bloom-core`](https://github.com/ephmrl-team/bloom-core)
  at `../bloom-core`; its `BloomRoot` binary target is fetched from the public
  [`bloom-root`](https://github.com/ephmrl-team/bloom-root) release asset
- For the scripts: `swiftformat`, `swiftlint`, `Pillow` and `ffmpeg` (see
  [`docs/device-workflow.md`](docs/device-workflow.md))

## Build

1. Clone both repositories side by side:
   ```bash
   git clone https://github.com/ephmrl-team/Bloom-iOS.git
   git clone https://github.com/ephmrl-team/bloom-core.git
   cd Bloom-iOS
   ```
2. Open `Bloom.xcodeproj`, select your team under *Signing & Capabilities*, and
   run. Or build from the command line:

```bash
xcodebuild -project Bloom.xcodeproj -scheme Bloom \
  -destination 'generic/platform=iOS' -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

`BloomRoot.xcframework` is not committed here: `BloomCore` resolves it from the
pinned `bloom-root` release asset. The old local `BloomRoot.xcframework`
directory is ignored if present. To build the SDK from source, see the
`bloom-root` repository.

## Checks and tests

```bash
./Scripts/verify.sh              # AGENTS.md length, file sizes, security audit, format, lint, builds
./Scripts/check-file-size.sh     # every source file <= 250 lines
./Scripts/security-audit.sh      # no print/NSLog, ATS exceptions, force try/cast, or secrets
swiftlint lint --strict          # rules from .swiftlint.yml; warnings fail
swiftformat --lint Bloom         # formatting from .swiftformat

# Shared logic tests live in the sibling package
cd ../bloom-core && ./Scripts/verify.sh
```

`Bloom.xctestplan` has **Default** (unit and UI tests) and **Performance**
(launch and scroll metrics, disabled by default). Locally tests run on a
connected iPhone:

```bash
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -only-testing:BloomTests

xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -only-testing:BloomUITests
```

`BloomTests/` covers app state, routing, chat lifecycle/feed/menu/threads,
keyboard tracking, voice encoding and playback polish, avatars, reply swipe,
day occlusion, link previews, formatting, welcome carousel and smoke checks.
Core logic tests (`BloomCoreTests`) live in `../bloom-core`.

CI (`.github/workflows/ci.yml`) checks out `Bloom-iOS` and `bloom-core` as
siblings inside `$GITHUB_WORKSPACE`, runs static checks, then builds Debug and
strict-concurrency variants and runs `BloomTests` on a simulator. Core tests
run in the `bloom-core` CI.

## Device workflow

```bash
./Scripts/run_on_iphone.sh              # build, install and launch on the connected iPhone
./Scripts/run_on_iphone.sh --release    # same, Release configuration
./Scripts/visual_check.sh screen --run  # screenshot -> build/screen.png
./Scripts/visual_check.sh anim 4        # 4 s recording -> build/sheet.png
```

Full setup, permissions and capture details are in
[`docs/device-workflow.md`](docs/device-workflow.md).

## App modes

The backend is selected at launch in
`../bloom-core/Sources/BloomCore/Bloom/App/AppMode.swift`:

- **dev** — default for Debug builds; talks to the real backend.
- **mock** — in-memory backend with fake users and chats, Debug-only and opt-in:
  `-AppMode=mock`, optionally `-MockScenario=empty|error|large`. In this mode
  *Continue with Face ID* enters the app without credentials. UI and
  performance tests use this mode.
- **release** — production; the real `BloomRoot` client is the only backend.

## Project layout

```
Bloom/
  App/          entry point, root view, auth flow, tabs
  Navigation/   Router, routes, app state
  Core/         Theme tokens
  Components/   reusable views (including the attachment picker)
  Constants/    shared constants
  Extensions/   shared view and type helpers
  Features/     Auth, ChatList, Chat, NewMessage, Profile, Settings (incl. QRCode), Saved, Debug
  Helpers/      small shared helpers
  State/        audio capture, voice recording and Opus encoding
  Resources/    bundled animation resources
  Assets.xcassets
BloomTests/             iOS/UI unit tests (Swift Testing)
BloomUITests/           UI tests (XCTest, mock backend)
BloomPerformanceTests/  launch and scroll metrics (device only)
Scripts/                build, device, capture and check scripts
docs/                   reference notes behind AGENTS.md
../bloom-core/          shared Swift package (BloomCore) + BloomCoreTests
```

## Security notes

- Messages and keys are handled by `BloomRoot` through `BloomCore`; this
  repository contains the UI and its secret-screen presentation.
- Credentials are stored in the Keychain as device-only items. The recovery key
  for *Continue with Face ID* is the one exception: it lives in the
  synchronizable `pw.bloomapp.icloud` service so the account can be restored on
  another device.
- Viewing the recovery phrase in Settings is gated by `LocalAuthentication`
  with `deviceOwnerAuthentication` (Face ID or device passcode). The app itself
  opens without a biometric check and is not Face ID-locked.
- Screens showing the recovery phrase or keys call `.hidesSensitiveContent()`,
  which covers them when the scene is captured or inactive.
- Logout keeps the local database key by design so the encrypted local database
  remains readable on the next launch.
- `Bloom/Info.plist` declares usage descriptions for the camera (avatar photos
  and QR scanning), microphone (voice messages), photo library (avatar) and
  Face ID (sign-in and recovery phrase). ATS stays on with no exceptions.

## Current limitations

- `BloomRoot` is distributed as a `bloom-root` release asset consumed by
  `BloomCore`; it is not committed to this repository.
- Message reactions are currently paused. The bubble menu exposes copy, reply,
  resend (unsent messages), forward and delete (for me / for everyone); chat
  deletion works from the chat header menu and the chat list.
- Relative avatar paths are resolved through `AvatarCDNBaseURL` in
  `Bloom/Info.plist` (currently `https://avatars.thebloom.pw`); change it if the
  avatar CDN moves.
- Local tests and profiling require a physical iPhone; CI uses a simulator for
  unit tests only.

## Docs and contributing

Read [`AGENTS.md`](AGENTS.md) before changing code. Deeper notes are in
[`docs/reference.md`](docs/reference.md), with focused guides in
[`docs/navigation.md`](docs/navigation.md),
[`docs/animations.md`](docs/animations.md),
[`docs/security.md`](docs/security.md) and
[`docs/device-workflow.md`](docs/device-workflow.md).

## License

Bloom is released under the **GNU GPLv3** license. See [LICENSE](LICENSE).
