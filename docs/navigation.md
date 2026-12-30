# Navigation and chrome

Read this before adding a screen, a route, a toolbar or a header/footer that floats over scrolling content.

## Routes

- App-level navigation goes through `Router` (`Navigation/Router.swift`): `push(_:)`, `pop()`,
  `presentModal(_:)`, `dismissModal()`. It owns `path: NavigationPath` for the Chats tab and
  `presentedSheet: ModalRoute?`; screen-level sheets are presented in `ContentView`'s single `.sheet`.
- Add a screen by extending `Route` (push) or `ModalRoute` (sheet) in `Navigation/Route.swift`, then handle it
  in the single `switch` in `RootView`/`ContentView`. The Settings tab owns its own `NavigationStack` and
  `SettingsRoute` stack (`Features/Settings/SettingsRoute.swift`); keep its destinations there. Never add
  another cross-screen navigation mechanism.
- Self-contained flows may own local presentation: `AuthFlow` has its own path, `AuthMnemonicRevealView`
  presents the quiz sheet, `LegalConsentText` presents legal document sheets, export/forward/legal views
  wrap their content in their own `NavigationStack`, and `SettingsView` owns the full-screen QR cover with a
  zoom transition (`SettingsQRCodeSheet`, `QRCodeTransition.id`). Do not use local sheet state for a new
  screen-level modal that belongs in `Router`.
- Selecting a chat while a sheet is open uses `selectChat(id:)`: it stashes a `pendingRoute` and dismisses the
  sheet, then `pushPendingRouteIfNeeded()` runs after the dismissal. Do not `push` and `dismiss` in parallel —
  the push is dropped by the system.
- `Router` is `@Observable` and injected once; screens read it from the environment. Do not pass a `Binding`
  to a path.

## Tabs and stacks

- `MainTabView` uses the native `TabView`. The Chats tab's `NavigationStack` is bound to `router.path`; the
  Settings tab owns a separate `NavigationStack` with `SettingsRoute`. Keep the system tab bar — no custom bar,
  no custom transitions between tabs.
- The tab bar is icons-only: `chat.bubbles` and `gear` are rendered from catalog images at 32 pt with
  accessibility labels from `Localizable.xcstrings`; the tab bar is not styled per screen.

## Toolbars

- Keep the system toolbar (`.toolbar`, `.principal`, `.navigationTitle`) and its own configuration. Only the
  chat list title is 18 pt bold rounded with a leading catalog icon at 23 pt and a 6 pt gap
  (`Theme.chatListTitle`, reference `ChatListTitle`). Every other `.principal` title is 17 pt semibold rounded
  (`Theme.toolbarTitle`, reference `ToolbarTitle`).
- Toolbar buttons carry an `accessibilityLabel`; icons are catalog images with `.renderingMode(.template)`.
  Never draw or generate an icon; existing system symbols are limited to the uses listed in `AGENTS.md`, so
  ask before adding a new one.

## Buttons

- A button is 44×44 pt by default (except the ones a screen sizes explicitly); the icon inside is 28×28 pt.
- Do not add a background to the toolbar yourself. When content must scroll under it, use `topVariableBlur()`
  and, for glass content inside the bar, `.sharedBackgroundVisibility(.hidden)`.

## Context menus

- Chat bubbles use the custom glass menu: `ChatContextMenuOverlay`/`ChatMenuControls` in a window overlay,
  driven by `ChatContextMenuModel`, `ChatMenuLayoutEngine` and
  `ChatMessageCollectionController.presentMenu(item:anchor:)`. It lifts the bubble, dims the backdrop and
  suspends the keyboard through `KeyboardTracker.suspendForContextMenu(viewportBottom:)`, then restores focus
  when the bubble returns.
- Menu actions live in `ChatMenuActions` (`copy`, optional `reply`, optional `resend` for unsent messages,
  optional `forward`, and delete: `delete` for unsent messages or `deleteForEveryone`/`deleteForMe` for sent
  ones). Reactions exist in `ChatReactionBar`/`ChatMenuConfiguration` but are still paused in
  `ChatMenuControls`/`ChatMenuLayoutEngine`.
- Do not replace the bubble menu with native `.contextMenu` or hand `UIContextMenuInteraction` a custom
  preview. The only native context menu is on chat list rows, built with `UIContextMenuConfiguration` in
  `ChatListViewController+Table.swift` (Pin/Unpin, Mute/Unmute, Delete chat; swipe actions cover pin/mute and
  delete as well).
- Menu icons follow one rule: primary (black in light, white in dark) for normal actions, red for destructive
  ones — `ChatMenuActionsView` uses `Theme.colors.text` and `Theme.colors.red` accordingly.

## Floating chrome

- `topVariableBlur()` (`Features/ChatList/ChatListModifiers.swift`, BlurUIKit `VariableBlur`) is required on
  every screen whose header or footer floats over scrolling content: chat list, chat, new message, mnemonic
  screens, settings. Hide the system edge effects on every SwiftUI `ScrollView`/`List` with
  `.scrollEdgeEffectHidden(true, for: .all)`; the UIKit message collection view already hides top, bottom,
  left and right edge effects. Only variable blur is used — do not replace it with an opaque fill or add a
  native `scrollEdgeEffectStyle`.
- In a bottom sheet with a toolbar, call `topVariableBlur(color:)` with the sheet's background color
  (export, forward and legal document sheets use `Theme.colors.secondaryBackground`), never the default screen
  background. The full-screen QR page uses black with `dimmingAlpha` (`Theme.qrCode.topBlurDimming`).
- Bottom chrome (composer) belongs in `safeAreaInset(edge: .bottom)`; the scroll view keeps
  `.defaultScrollAnchor(.bottom)` and hides the keyboard on `.onScrollPhaseChange` through
  `KeyboardTracker.dismiss()`. `.scrollDismissesKeyboard` is not used on the chat: its modes drop the
  keyboard without the composer animation.
