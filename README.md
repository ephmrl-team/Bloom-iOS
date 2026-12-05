<div align="center">

  <img src="https://github.com/user-attachments/assets/e54561b6-0a13-4fbb-af9f-88e0ea252e42" alt="Bloom Logo" width="150"/>
  <br/>

  # Bloom

  **Secured as a bank · Simple as SMS · Fast as Formula 1**

  <p align="center">
    <a href="https://developer.apple.com/ios/"><img src="https://img.shields.io/badge/iOS-26.0%2B-black?style=for-the-badge&logo=apple" alt="iOS 26+"/></a>
    <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-5.0-orange?style=for-the-badge&logo=swift" alt="Swift 5"/></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-green?style=for-the-badge" alt="License GPLv3"/></a>
  </p>

  <p align="center">
    An end-to-end encrypted iOS messenger written in Swift and SwiftUI.
  </p>
</div>

---

## What Bloom is

A native iPhone and iPad messenger. An account is a 12-word recovery phrase
instead of a password; messages are decrypted on the device by the backend
client. The interface is plain SwiftUI: native tabs, native toolbars, Liquid
Glass, and a thin `NavigationPath` router on top.

## What is in the app

- **Onboarding** — an endless slider: the app itself, then three promises
  (encryption, easy conversations, sync). Sign in with iCloud or with a
  recovery phrase.
- **Recovery phrase** — shown once after registration with a "test yourself"
  quiz, hidden from the app switcher and from screenshots.
- **Chats** — list sorted by the last message, with a live socket status in the
  header, empty and error states, and search that opens its own results screen:
  matching chats as an avatar strip, people from the backend below it. Message
  history is cache-first with pagination and optimistic sending. A long press
  lifts a bubble into a custom glass menu — quick reactions plus copy, reply,
  forward and delete — with the keyboard put away and the messages held in place
  under it.
- **New message** — global user search with a pending-chat flow: the chat opens
  instantly and fills in once the backend answers.
- **Saved** — reserved for kept messages; currently an empty state.
- **Settings** — profile summary, appearance (accent colour, clear glass,
  light/dark/system), encryption keys and fingerprint, recovery phrase, storage
  usage, notifications, language and log out.
- **Localization** — English and Russian in `Bloom/Localizable.xcstrings`.

## Stack

| Area | What we use |
|---|---|
| UI | SwiftUI, Liquid Glass (`glassEffect`, `GlassEffectContainer`) |
| Navigation | Native `TabView` per tab, `NavigationStack`, `NavigationPath` based `Router` |
| State | Swift Observation (`@Observable`), injected through `.environment` |
| Icons | One asset catalog (`Bloom/Assets.xcassets`), template SVGs and the app logo |
| Blur | `BlurUIKit` / `BlurSwiftUI` variable blur |
| Skeletons | `Skullet-X` shimmer placeholders for the chat list and messages |
| Collections | `swift-collections` (`Deque` for message lists) |
| Mnemonic | `Bip39.swift` (BIP39 validation and entropy handling) |
| Backend | `BloomRoot.xcframework` — the [`bloom-root`](https://github.com/ephmrl-team/bloom-root) Go SDK, built with `gomobile bind`; **not in this repository** |
| Storage | Keychain for credentials, encrypted SQLite inside the SDK for messages and chats |

Language mode is `SWIFT_VERSION = 5.0` with approachable concurrency and
`MainActor` as the default isolation. Deployment target is iOS 26.0.

## Getting started

### Requirements

- Xcode 26 or newer
- iOS 26 device (the project is built and tested on physical devices)

### Build

1. Clone the repository:
   ```bash
   git clone https://github.com/ephmrl-team/Bloom-iOS.git
   cd Bloom-iOS
   ```
2. Put `BloomRoot.xcframework` in the repository root. The project links it and
   will not compile without it; the binary is distributed separately. To build it
   from [`bloom-root`](https://github.com/ephmrl-team/bloom-root):
   ```bash
   go install golang.org/x/mobile/cmd/gomobile@latest && gomobile init
   git clone https://github.com/ephmrl-team/bloom-root && cd bloom-root
   gomobile bind -target=ios -o BloomRoot.xcframework ./client
   ```
3. Open `Bloom.xcodeproj`, pick your team under *Signing & Capabilities*, and run.

Command line:

```bash
xcodebuild -project Bloom.xcodeproj -scheme Bloom \
  -destination 'generic/platform=iOS' -configuration Debug CODE_SIGNING_ALLOWED=NO build

xcodebuild -project Bloom.xcodeproj -scheme Bloom \
  -destination 'generic/platform=iOS' -configuration Release CODE_SIGNING_ALLOWED=NO build
```

### Checks

```bash
./Scripts/verify.sh              # everything below in one gate: docs, sizes, security, format, lint, builds
./Scripts/check-file-size.sh     # every source file ≤ 250 lines
./Scripts/security-audit.sh      # no print/NSLog, no ATS exceptions, no force try/cast, no secrets
swiftlint lint --strict          # style rules from .swiftlint.yml, warnings are failures
swiftformat --lint Bloom         # formatting from .swiftformat
```

CI (`.github/workflows/ci.yml`) runs the checks on every push and pull request, then builds Debug and
a strict-concurrency variant and runs the unit tests. The build job is skipped while
`BloomRoot.xcframework` is absent, because the app cannot link without it.

### Device workflow (USB iPhone)

```bash
./Scripts/run_on_iphone.sh              # build, install and launch on the connected iPhone
./Scripts/run_on_iphone.sh --release     # same, Release configuration
./Scripts/visual_check.sh screen --run  # screenshot -> build/screen.png -> vision review
./Scripts/visual_check.sh anim 4        # 4 s recording -> build/sheet.png -> animation review
```

The capture tools need Camera and Screen Recording permission for the terminal. Full instructions and the
tool list are in [`docs/device-workflow.md`](docs/device-workflow.md).

### App modes

The app picks its backend at launch (`Bloom/App/AppMode.swift`):

- **dev** — the default for Debug builds: the real backend.
- **mock** — in-memory backend with fake users and chats, Debug only and opt-in:
  `-AppMode=mock`, optionally `-MockScenario=empty|error|large`. In this mode
  *Continue with iCloud* opens the chats without any credentials. UI and
  performance tests launch the app this way.
- **release** — production. The real `BloomRoot` client is the only backend.

## Tests

`Bloom.xctestplan` holds two configurations: **Default** (unit and UI tests)
and **Performance** (launch time and scroll hitches, disabled by default). Tests
run on a physical device; the project never uses a simulator outside CI.

```bash
# unit tests
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -only-testing:BloomTests

# UI tests, mock backend
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -only-testing:BloomUITests
```

## Project layout

```
Bloom/
  App/          entry point, root view, auth flow, tabs
  Navigation/   Router, routes, app state
  State/        BloomManager, MessagesStore, audio, API layer, models, mocks
  Core/         Theme tokens
  Components/   reusable views
  Features/     Auth, ChatList, Chat, NewMessage, Profile, Settings, Saved
  Assets.xcassets
BloomTests/             unit tests (Swift Testing)
BloomUITests/           UI tests (XCTest, run against the mock backend)
BloomPerformanceTests/  launch and scroll metrics (device only)
Scripts/                file size and security checks
docs/                   reference notes behind AGENTS.md
```

## Security status — read before trusting claims

- Messages and keys are handled by `BloomRoot`; this repository contains the UI
  and the local credential handling.
- Credentials live in the Keychain as device-only items. The one exception is the
  recovery key for *Continue with iCloud*, which is stored in a separate
  synchronizable Keychain service (`pw.bloomapp.icloud`) so the account can be
  restored on another device.
- Showing the recovery phrase again is gated by `LocalAuthentication` with
  `deviceOwnerAuthentication` (Face ID, or the device passcode as fallback), and
  `NSFaceIDUsageDescription` is set. The app itself still opens without a
  biometric check — do not describe it as Face ID locked.
- Screens that show the recovery phrase are hidden from the app switcher.
- A local database written by an older build is rebuilt once on launch instead of
  trapping the app in a failing state; the database key in the Keychain is kept.

## Contributing

Read [`AGENTS.md`](AGENTS.md) before changing code: it holds the invariants for
builds, style, security, scope and git. Deeper notes — performance budgets,
UIKit/Objective-C policy, commit format — are in
[`docs/reference.md`](docs/reference.md).

## License

Bloom is released under the **GNU GPLv3** license. See [LICENSE](LICENSE).
You may use, study, share and modify the software as long as derivative work
stays open source.
