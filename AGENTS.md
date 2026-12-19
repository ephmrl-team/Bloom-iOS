# AGENTS.md — Bloom iOS

Rules for agents working here — hard rules unless marked "prefer". Deeper notes live in `docs/` (start with `docs/reference.md`):

## Where to look first

`docs/animations.md` (Liquid Glass, keyboard, composer) · `docs/navigation.md` (screens, routes, toolbars, blur)
`docs/security.md` (mnemonic, Keychain, logging) · `docs/device-workflow.md` (USB iPhone, screenshots, sheets)

## Project

- iOS 26.0+ iPhone messenger, SwiftUI only. Bundle `pw.ephmrl.bloom`, single target `Bloom`, scheme `Bloom`.
- Swift 5.0 with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`: everything is main-actor unless marked
  otherwise. Move parsing, crypto, audio and I/O off it with `nonisolated`, an `actor` or `@concurrent`.
- State: `@Observable` injected with `.environment(...)`. Never add `ObservableObject`, `@Published` or Combine.
- Navigation: app routes use `Navigation/Router.swift` (`Route`, `ModalRoute`); Settings keeps its own `SettingsRoute` stack. No other cross-screen mechanism.
- Platform-independent logic and tests live in the local Swift package `../bloom-core` (`BloomCore`); import it,
  never `BloomRoot`. `BloomCore` is a trust boundary: validate payloads and log decode failures.
- Sources sit in a file-system-synchronized group: new files under `Bloom/` are picked up automatically.
  Never edit `project.pbxproj` to add Swift files — only for build settings, targets or packages.
- macOS scripts live in `Scripts/` only, never in `Bloom/`; artefacts go to `build/`. No Homebrew on this
  legacy Intel Mac: use installed tools or official upstream tarballs unpacked outside the repository.

## Code style

- One primary type per file, named after the file. Features in `Features/<Feature>/`, shared UI in
  `Components/`, extensions in `Extensions/<Type>+<Purpose>.swift`, models in `State/Models/`.
- Limits: file ≤ 250 lines (soft 150), type ≤ 200, function ≤ 40 (soft 25), `body` ≤ 50 (soft 30),
  parameters ≤ 6 (soft 4), nesting ≤ 4. Extract a subview or helper instead of growing a file.
- 4-space indent, ≤ 120 columns, no trailing whitespace. `private` by default, `let` over `var`,
  early `guard` exits, no commented-out code except deliberately parked feature stubs.
- No `print(`, no `NSLog(`: use `os.Logger` (`Extensions/Logger+Bloom.swift`). No `!`, `try!`, `as!`,
  `fatalError` outside tests and previews.
- Use catalog icons from `Bloom/Assets.xcassets` as `Image("<name>").renderingMode(.template)`; never draw or
  generate one. Existing system symbols (`arrow.up`, `lock.fill`, empty/error glyphs) stay; ask before adding a new icon.
- Colors, spacing, radii, borders and toolbar title metrics come from `Theme` (`Bloom/Core/Theme.swift`).
  No literal colors or magic spacing in views — add a token when one is missing. Buttons: 44×44, icon 28×28.
- Only the chat list title is 18 pt bold rounded with a leading 23 pt catalog icon and a 6 pt gap
  (`Theme.chatListTitle`). Every other toolbar title is 17 pt semibold rounded (`Theme.toolbarTitle`).
- User-facing strings go into `Bloom/Localizable.xcstrings` (en + ru). No hardcoded literals in new code.
- Floating chrome uses `topVariableBlur()`; hide system edge effects with `.scrollEdgeEffectHidden(true, for: .all)`.

## Security

- Never log, print or paste secrets; only the recovery key may sync via the dedicated iCloud Keychain store.
- Keychain writes use `ThisDeviceOnly` locally; the iCloud recovery key uses `WhenUnlocked` and
  `kSecAttrSynchronizable`, with typed errors instead of swallowing them.
- ATS stays on. No new permissions, SDKs, endpoints or entitlements without asking first.
- Do not weaken Keychain or biometric handling, and do not claim protections the code does not implement.

## Scope and tests

- Touch only the files the task needs. No drive-by refactors, renames or reformatting.
- Add tests only when asked or for a bug fix (bug fixes ship a regression test); unit tests use Swift Testing in `BloomTests/`.
- Never change bundle ID, deployment target, signing, Swift version or actor-isolation defaults unless asked.

## Git

- **Run `git commit` or `git push` only when the maintainer explicitly asks in the current task.** Never
  `git push --force`, rewrite history or discard work you did not create.

## Autonomous pipeline — run it yourself on every task

1. Read the `docs/*.md` above, then the target files. Edit only what the task needs.
2. Run `./Scripts/verify.sh` (AGENTS.md length, file sizes, security audit, swiftformat, `swiftlint --strict`,
   Debug build, strict-concurrency build) and fix every failure until it exits 0.
3. The USB iPhone stays connected for the whole task: after `Bloom/` changes run `./Scripts/run_on_iphone.sh`
   (`BLOOM_LAUNCH_ARGS` for extra launch arguments) and report install and launch; if it drops off, say so.
4. Changed UI, layout or animation → `./Scripts/visual_check.sh screen` (or `anim 4`), inspect the image with
   native vision, fix clear defects. Two iterations at most. If capture fails, say so and list exactly what to
   check on the phone.
5. Report changed files, the result of each command, what was not verified, whether `README.md` changed.

**No simulator locally, ever.** Builds use `-destination 'generic/platform=iOS'`; local tests run on the connected
phone when asked. CI may run unit tests on a simulator when `BloomRoot.xcframework` is present.
