# Bloom — reference notes

Optional detail behind [`AGENTS.md`](../AGENTS.md). Nothing here overrides the invariants there; this file
exists so the rules loaded in every session stay short.

## Toolchain facts

- Xcode 26+, deployment target iOS 26.0, iPhone-only app target
  (`TARGETED_DEVICE_FAMILY = 1`; the project default `"1,2"` is overridden on the Bloom target).
- `SWIFT_VERSION = 5.0`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`,
  `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY = YES`, `ENABLE_USER_SCRIPT_SANDBOXING = YES`.
- Debug builds with `-Onone`; Release uses whole-module optimization. The shared scheme's Run action uses
  Debug, so `#if DEBUG` code executes on a normal run; Profile and Archive use Release.
- Dependencies: local package `../bloom-core` (`BloomCore`; its `BloomRoot` binary target is fetched from the
  public `bloom-root` release asset, and it brings `Bip39` and `swift-collections`), plus
  `BlurUIKit`/`BlurSwiftUI`, `lottie-ios`, `Skullet-X`, `Blobs`, `libwebp-Xcode` and `swift-collections`
  (`DequeModule` is linked because `MessagesStore.data` exposes `Deque`).
- Platform-independent logic (API, BloomRoot client, models, `BloomManager`, `MessagesStore`, mocks, export,
  grouping, fingerprint, keychain and mnemonic helpers) lives in `../bloom-core` and is tested by `BloomCoreTests`.
  Bloom-iOS keeps only UI, UIKit and iOS-specific tests.
- `Bloom.xctestplan` holds two configurations: **Default** (unit + UI tests) and **Performance**
  (launch and scroll metrics, disabled by default).

## Commands

```bash
# Release build
xcodebuild -project Bloom.xcodeproj -scheme Bloom \
  -destination 'generic/platform=iOS' -configuration Release CODE_SIGNING_ALLOWED=NO build

# Static analyzer
xcodebuild -project Bloom.xcodeproj -scheme Bloom -destination 'generic/platform=iOS' analyze

# Tests (physical device only; list devices first)
xcrun devicectl list devices
xcodebuild -project Bloom.xcodeproj -scheme Bloom -showdestinations
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -enableCodeCoverage YES \
  -resultBundlePath build/TestResults.xcresult

# Sanitizers (ASan and TSan cannot be combined)
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' \
  -enableAddressSanitizer YES -enableUndefinedBehaviorSanitizer YES
xcodebuild test -project Bloom.xcodeproj -scheme Bloom \
  -destination 'platform=iOS,id=<DEVICE ID>' -enableThreadSanitizer YES
```

Verifying that an iOS 26 symbol exists before using it:

```bash
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
grep -n "<symbolName>" $(find "$SDK/System/Library/Frameworks/SwiftUI.framework" \
  -name 'arm64e-apple-ios.swiftinterface')
grep -rn "<symbolName>" "$SDK/System/Library/Frameworks/UIKit.framework/Headers"
```

## CI

`.github/workflows/ci.yml` runs on `macos-26`:

1. `static-checks` — AGENTS.md length, `./Scripts/check-file-size.sh`, `./Scripts/security-audit.sh`,
   `swiftformat --lint Bloom`, `swiftlint lint --strict`.
2. `build-and-test` — checks out `Bloom-iOS` and `bloom-core` as sibling folders in `$GITHUB_WORKSPACE`, runs
   the Debug build, strict-concurrency build, then `BloomTests` on a simulator. Core tests run in `bloom-core` CI.
   `../bloom-core` resolves as a local package because both repositories sit side by side.

Simulator use is allowed inside CI only. Locally, every build, test and profile run targets a physical device.

## Performance budgets

| Metric | Budget |
|---|---|
| Frame time on ProMotion devices | ≤ 8.3 ms, never > 16.6 ms in steady state |
| Hitch time ratio during scroll/transitions | < 5 ms/s |
| Cold launch to first interactive frame | record a baseline, no regression > 10 % |
| Main-thread hang | none ≥ 250 ms |
| Memory during a 60 s scripted chat scroll | no unbounded growth, no leaks |

Measure with Instruments (SwiftUI, Time Profiler, Hangs, Hitches, Allocations, Leaks) on a physical device in
Release without a debugger attached, and with `XCTHitchMetric`, `XCTCPUMetric`, `XCTMemoryMetric` and
`XCTApplicationLaunchMetric` in `BloomPerformanceTests` (add `XCTClockMetric`/`XCTOSSignpostMetric` when a
test needs them). Record baselines with the test results and note device model, OS and Xcode version; there
is no committed `BloomPerformanceTests/Baselines/` directory yet.

SwiftUI specifics: no sorting, filtering or formatting in `body`; stable `Identifiable` ids in `ForEach`;
`LazyVStack`/`List` for long collections; no `AnyView`; pass values instead of whole stores; animate
compositor-only properties (opacity, offset, scale) rather than layout sizes; use `Canvas`/`drawingGroup` for
heavy drawing; decode and downsample images off the main thread.

## Settings design

Every Settings screen follows the same structure. Use these existing tokens; do not invent a new card,
radius, font or inset for one screen.

- Screen chrome: `Theme.colors.settingsBackground` (the section gray), `.scrollIndicators(.hidden)`,
  `.scrollEdgeEffectHidden(true, for: .all)`, `.toolbarTitle(...)`, `.topVariableBlur(color:
  Theme.colors.settingsBackground)`.
- Scroll edges: 16 pt top and bottom everywhere (`SettingsLayout.topContentMargin` and
  `SettingsLayout.bottomContentMargin`). ScrollView screens use `.padding(.vertical, 16)` and do not add an
  extra bottom `contentMargins`; List screens use `.contentMargins(.top, 16)` and `.contentMargins(.bottom,
  16)`. The floating tab bar handles its own safe area, so there is no 96 pt bottom spacer.
- ScrollView screens: content gets `.padding(.horizontal, Theme.spacing.lg)` (16). List screens use
  `SettingsLayout.topContentMargin` above the first card and the same bottom margin.
- Cards: `Theme.colors.settingsCard` (white in light mode), `RoundedRectangle(cornerRadius: Theme.radius.xl,
  style: .continuous)` (28), inner padding `Theme.spacing.lg` (16). The same radius applies to key fields,
  footer buttons, storage cards and the server status cards. List rows use `settingsCard` as their
  `listRowBackground`.
- Checkerboard cards: sections using `PhraseBackdropView` (recovery phrase, fingerprint cards, appearance
  preview) use `Theme.colors.settingsBackground` as their background and a 1 pt
  `Theme.colors.sectionForeground` stroke; their footer/action surfaces stay `Theme.colors.settingsCard`.
- Spacing: `SettingsLayout.sectionSpacing` (24) between every section/card; `SettingsLayout.captionSpacing` (10)
  between a block and its caption or a section label and its field; 4 pt between the profile name and its
  username/status subtitle (`Theme.spacing.xs`).
- Type: section headers 17 semibold rounded secondary; rows 17 rounded; values and metadata 16 rounded
  (medium for secondary metadata); captions 15 medium rounded secondary; card titles 20 bold rounded;
  action buttons 18 semibold; keys 16 monospaced.
- Rows: `SettingsRowView` inside `SettingsCard` with `SettingsCardDivider` and `.settingsCardRow()` (12/16
  insets, 30 pt icon badge, 16 pt icon gap). `SettingsRowLink` wraps the row content in a direct
  `NavigationLink(value:)` with `.buttonStyle(.plain)`; do not use a hidden background NavigationLink (breaks
  pushes in ScrollView) or let List add a second system chevron. Full-color badges use `SettingsColoredIcon`
  (WebP resources under `Bloom/Resources/`, because asset catalogs ignore WebP); template catalog icons stay in
  `Assets.xcassets`. The About links card uses `SettingsRowView` with the optional icon omitted and its own row
  padding/divider inset.
- Main Settings header: reuse the profile screen components instead of a separate header —
  `ProfileHeaderView`, `ProfileScrollState`, `ProfileFloatingAvatarView`, `ProfileFloatingNameView`,
  `profileToolbarBlur(scrollState:color:)` and `ProfileEditToolbarButton`. It keeps the same
  `scrollState.avatarTopPadding`, gooey avatar merge and floating name; the QR button stays leading. The
  profile name/subtitle spacing is 4 pt on both screens.
- Primary actions: full width, `SettingsLayout.actionButtonHeight` (52), `Theme.colors.settingsCard` background,
  `Theme.radius.xl`. Single buttons in Settings are at least 52 pt tall. Key rows use
  `SettingsLayout.keyRowHeight` (52) and a 24 pt copy icon.
- Modular structure: build Settings screens from `SettingsCard`, `SettingsCardDivider`, `SettingsRowView`,
  `SettingsRowLink`, `settingsCardRow()`/`settingsRowStyle()`, `StorageHeroCard` and `StorageProgressCard`.
  Extend or reuse these components instead of rewriting a screen from scratch.
- Settings routes: main screen with the profile header, QR full-screen cover and shared Edit button; Storage &
  cache hub with Cloud storage and Local cache detail screens; Server status screen.
- QR page: opened from the leading QR toolbar button in Settings as a full-screen cover with a zoom transition
  (`QRCodeTransition.id`); tokens live in `Theme.qrCode`, camera and scanner code in
  `Features/Settings/QRCode/`.

## UIKit and Objective-C policy

Prefer UIKit over SwiftUI where UIKit is the better fit: custom scroll/list layouts, cell reuse, precise
gestures, text input and keyboard geometry, or anything that would otherwise need a `UIViewRepresentable`
workaround. SwiftUI is still fine for ordinary screens such as Settings; mix the two instead of forcing one
framework. Precedents: the chat list and message list are UIKit (`ChatListViewController`,
`ChatMessageCollectionController`), and `Features/Chat/ChatFooter/KeyboardTrackerHost.swift` bridges the
keyboard. Use Objective-C only for a measured CPU-bound hot loop, in `Bloom/Native/`, with class prefix
`BLM`, ARC, `NS_ASSUME_NONNULL_BEGIN`, lightweight generics, no per-call allocation and `os_log` with
`%{private}`.

A replacement is accepted only with a before/after measurement on a physical device, a Release build, an
improvement of ≥ 15 % on the target metric (or ≥ 1 ms per frame at p95), and a committed performance test.
Candidates worth measuring, not assumed wins: audio level processing, hex/byte conversions, hashing and
diffing large message arrays, per-frame `CALayer` updates, keyboard-driven layouts.

## Security detail

- `../bloom-core/Sources/BloomCore/Bloom/Helpers/KeychainHelper.swift` writes `kSecClassGenericPassword` items with
  `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, uses `SecItemUpdate` first, throws typed `KeychainError`
  values and logs only statuses. Local service `pw.bloomapp.auth` holds the database key and fingerprint
  trust records. Never add `kSecAttrSynchronizable` to local items; `ICloudKeychain` is the only synchronizable
  store and holds only the recovery key.
- The recovery phrase reveal is gated by `PhraseUnlock` using `LAContext` and
  `.deviceOwnerAuthentication` (Face ID with device passcode fallback; it returns true when the device has
  neither). The app itself is not Face ID-locked. Do not add an "isUnlocked" flag as a substitute for
  `SecAccessControl` if an app-wide lock is added later.
- Files with user data use `FileProtectionType.complete`; audio recordings live in the temporary directory
  and are deleted after send or cancel.
- Every change to secrets, storage, networking or input parsing needs tests in `../bloom-core/Tests/BloomCoreTests/`
  or `BloomTests/` (Swift Testing): Keychain attributes and round trip, mnemonic validation, hostile JSON decoding,
  and no secret in logs.

## Testing notes

- Unit tests are deterministic and fast (< 100 ms), with no network, no production Keychain service name and
  no real clock or randomness — inject small protocols.
- `BloomRoot` access goes behind a protocol (`../bloom-core/Sources/BloomCore/Bloom/State/API/BloomAPI.swift`) so
  tests use `FakeAPI` in `BloomCoreTests`.
- UI tests prefer accessibility identifiers, but some system/menu/alert controls are queried by visible label
  (`Report`, `Copy`, `Search`, `Spam`). Coverage target for new non-UI logic: ≥ 80 %.

## Commit messages

Single-line subject, English, imperative mood, capitalized first word (`Add`, `Fix`, `Show`, `Split`,
`Remove`…), ≤ 72 characters, no trailing period, no Conventional Commits prefixes, no ticket numbers. Use the
body (blank line, wrapped at 72 columns, bullets with `-`) only for the reason behind a non-obvious change,
verification commands, before/after numbers, or what was not verified.

## Dependencies and history

- Prefer the platform SDK. A new package needs maintainer approval, a version range, a GPLv3-compatible
  license and a note about the data it can access.
- Do not commit `DerivedData/`, `build/`, `*.xcuserstate`, `xcuserdata/`, `*.xcresult`, signing material or
  `BloomRoot.xcframework`. `BloomRoot` is consumed from the `bloom-root` release asset via `BloomCore`. Commit
  `Package.resolved` when it changes.
- `README.md` is the user-facing setup and limitations reference; update it when behavior or supported
  devices change.
