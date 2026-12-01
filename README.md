# ClipDock

Native macOS 14+ clipboard manager — *"The clipboard manager anyone can use in 60 seconds, with power features that stay out of the way until you want them."*

## Features Implemented (v1.0 MVP + v1.1 Smart Pack)

- **Capture & Dedupe:** Polls `NSPasteboard` (~0.4 s, configurable in Power Mode); detects text, rich text, links, images, files, colors, and code; SHA-256 deduplication; 1 MB UTF-8 safe text cap; image attachment storage & size cap.
- **Quick Panel:** Non-activating floating `NSPanel` on customizable global shortcut (`⇧⌘V` default with conflict detection + unremovable `⌥⌘,` Settings shortcut). Supports **Centered List** (`420×520`, 44/32 pt rows) and **Bottom Card Strip** (`180 pt` cards), FTS5 + substring search, filter chips, source app & date filters, full keyboard navigation (`↑/↓`, `Enter`, `⌥Enter` plain text, `⇧Enter` Paste+Enter, `⌘1–9`, `Space` Quick Look + in-panel editing, `⌘P`, `⌫`, `⌘K`, `⌘,`, `Esc`).
- **v1.1 Smart Pack (every feature behind a toggle):**
  - **Background Image OCR (Apple Vision):** Extracts searchable FTS5 text from copied screenshots on-device at low priority + on-demand OCR in Quick Look.
  - **Rich Previews:** Syntax-highlighted code & pretty JSON view, CSS color swatches (`#hex`, `rgb()`, `hsl()`), opt-in link titles & favicons (SSRF-guarded, off by default), one-click `mailto:` / `tel:` entity actions.
  - **Context-Aware Smart Actions (`⌘K` & Quick Look):** Format/minify JSON, Base64 encode/decode, URL encode/decode, clean URL tracking params, extract links, case transforms, trim, sort/dedupe lines, strip HTML, and **Paste as File** (`.txt` / `.json` / `.png`).
  - **Instant Calculator:** Safe arithmetic parser showing one-click `= result` badges on copied math expressions.
  - **IDE Source Anchors:** Captures active source filename from Xcode, VS Code, Cursor, JetBrains, Zed, Nova, and Sublime Text.
  - **Shortcuts & Spotlight:** Native `AppIntents` (`Get Latest Clip`, `Search ClipDock History`, `Save Text to ClipDock`) and opt-in CoreSpotlight indexing (sensitive items always excluded).
  - **Local Usage Stats:** On-device top apps, reuse counts, and estimated time saved.
- **Copy-only by default, Auto-paste opt-in:** Explains and checks macOS Accessibility permission cleanly.
- **Pinboards, Snippets & Queue Paste:** Named color-coded Pinboards, separate Snippets tab (with Power Mode abbreviations), FIFO Queue Mode (`⇧⌘B` / split by lines or commas).
- **Privacy & Security:** Password manager defaults ignored, mandatory concealed/transient/auto-generated pasteboard filters, Universal Clipboard ignore, Pause & Ignore Next Copy (`⌥`-click menu bar or menu item), Luhn credit card / API key / private key / gov-ID detection with masking & auto-expiry (10 min – 7 days), window-aware pause on login pages, Touch ID panel unlock, hide panel during screen sharing/recording (`NSWindow.sharingType = .none`), clear on quit.
- **Storage Manager, Export/Import, Onboarding, Fix-it & URL Scheme:** Live space breakdown, delete by app/type/age (pinned exempt), JSON/CSV/text export (sensitive excluded unless confirmed), read-only Maccy & Flycut importers, 4-screen Onboarding, Fix-it diagnostics (with signature-change check & redacted report), `clipdock://open|toggle|queue|pause|settings`.

## Run Tests & Build

```bash
# Run all unit & performance tests
./scripts/test.sh

# Build host-architecture macOS app bundle
./scripts/build-app.sh
open build/ClipDock.app

# Build universal binary (arm64 + x86_64)
./scripts/build-app.sh --universal
```

> **Xcode / SwiftPM:** `Package.swift` opens directly in Xcode (`open Package.swift`). The scripts in `scripts/` compile directly via `swiftc` so builds and tests work even with Command Line Tools only.

## Code Signing, Notarization, DMG & Homebrew

### 1. Avoid Accessibility Re-Prompts During Development
macOS ties Accessibility permission to your app's code signature. Ad-hoc signing (`-`) changes the hash every rebuild. Create a free local self-signed Code Signing certificate in **Keychain Access → Certificate Assistant → Create a Certificate…** (e.g. `ClipDock Dev`), then build with:

```bash
CLIPDOCK_SIGN_IDENTITY="ClipDock Dev" ./scripts/build-app.sh
```

### 2. Release Signing, Notarized DMG & Homebrew Cask
Always use the same **Developer ID Application** certificate across releases so upgrading never forces users to re-grant Accessibility:

```bash
# 1. Universal binary signed with Hardened Runtime + secure timestamp
CLIPDOCK_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/build-app.sh --universal

# 2. Verify signature
codesign --verify --deep --strict --verbose=2 build/ClipDock.app

# 3. Package DMG
hdiutil create -volname "ClipDock" -srcfolder build/ClipDock.app -ov -format UDZO build/ClipDock-0.1.0.dmg

# 4. Notarize & staple (requires stored notarytool keychain profile)
xcrun notarytool submit build/ClipDock-0.1.0.dmg --keychain-profile "notary-profile" --wait
xcrun stapler staple build/ClipDock-0.1.0.dmg

# 5. Compute SHA-256 for packaging/clipdock.rb Homebrew Cask
shasum -a 256 build/ClipDock-0.1.0.dmg
```

See [packaging/clipdock.rb](packaging/clipdock.rb) for the Homebrew Cask template. Optional Sparkle updates stay disabled in v1 builds so ClipDock makes zero network calls until you wire a signed appcast feed.
