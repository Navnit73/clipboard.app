# Mac Clipboard Manager: Competitor-Informed Build Prompt for Claude (v2)

> Working name: **ClipDock** (rename freely, and do not use a competitor's name such as Clipy, ClipMenu, Maccy or Paste).
> v2 adds competitor research, a gap analysis, new features, and a rewritten Claude prompt.
> Sources: your _Mac Clipboard Manager SEO Strategy_ workbook, plus the public GitHub READMEs of Maccy, Clipy, Deck, OneClip, Clipbara, ClipPocket and PasteMemo (read in this session). Paste, PastePal, Raycast and Alfred are described from general knowledge and are marked **verify** because I could not open their sites.

---

## 1. Demand signals from your SEO workbook

| Search demand                                                                                    | What it means for the product                                        |
| ------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------- |
| "clipboard history for mac", "copy history mac", "how to see clipboard history on mac"           | History must be one keystroke away, with zero setup to view it.      |
| "clipboard shortcut", "mac clipboard history shortcut"                                           | Global hotkey is the main entry. Customizable and conflict-checked.  |
| "how to find previous copied text", "recover clipboard history"                                  | Persistent history plus fast search.                                 |
| "clear clipboard mac"                                                                            | Clear one, clear all, clear on quit, ignore next copy.               |
| "exclude apps clipboard history", "clipboard privacy mac", "private / offline clipboard manager" | Ignored apps, sensitive-data detection, local-only storage.          |
| "clipboard manager with image history" and "with search"                                         | Images and search are first-class.                                   |
| "clipboard snippets mac", "paste plain text mac", "multi clipboard mac"                          | Snippets, plain-text paste, queue/multi paste.                       |
| "clipboard history limit mac", "export clipboard history mac"                                    | Retention controls, export/import.                                   |
| "clipboard sync mac iphone", "apple universal clipboard"                                         | Optional iCloud sync, ignoring Universal Clipboard when wanted.      |
| "free clipboard manager mac", "open source clipboard manager mac"                                | Generous free tier, transparent privacy.                             |
| Competitor terms (Maccy, Paste, CopyClip, Flycut, ClipMenu/Clipy, PastePal, Raycast)             | Users compare on simplicity, price, privacy and power features.      |
| Use-case pages (developers, writers, designers, support, data entry)                             | Content-aware previews, templates and queue paste for repeated work. |

---

## 2. Competitor research

### 2.1 What I could read directly (GitHub READMEs)

| App                                               | Positioning                                                                                               | Strengths worth learning from                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | Gaps / opportunities                                                                                                                                                                      |
| ------------------------------------------------- | --------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Maccy** (open source, MIT, macOS 14+)           | Lightweight, keyboard-first, free                                                                         | Very simple flow: hotkey, type, Enter. `⌥Enter` paste, `⌥⇧Enter` plain-text paste, `⌥P` pin, ignore-next-copy, ignore custom pasteboard types (TransientType, ConcealedType, AutoGeneratedType plus common password manager types), Universal Clipboard ignore option, Homebrew install, localized via Weblate. FAQ shows real pain points: auto-paste needs Accessibility, hotkey conflicts, hotkeys failing in password fields.                                                                                                                                                    | Minimal feature set: no image-first browsing, no snippets library, no queue, no sync, plain list UI. Setup issues need clearer in-app help. Some settings need Terminal `defaults write`. |
| **Clipy** (open source, MIT, macOS 13+)           | Classic menu-style history plus snippets                                                                  | Separate hotkeys for Main menu, History and Snippets; a Settings hotkey that cannot be removed so users never lock themselves out; clear privacy doc; signing note about Accessibility being tied to code signature.                                                                                                                                                                                                                                                                                                                                                                 | Menu-style UI feels dated; no search-first workflow; no modern previews.                                                                                                                  |
| **Flycut**                                        | Developer-focused, minimalist (my README fetch failed, so details are from general knowledge, **verify**) | Bezel-style quick access, small footprint.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | Text-only, limited modern features.                                                                                                                                                       |
| **Deck** (macOS 14+, AGPL core)                   | "Modern, native, privacy-first" power app                                                                 | Semantic search (on-device NLEmbedding), regex and slash-filters (by app, date, type), tags and smart categories, OCR, templates, text transforms (JSON, Base64, URL encode, case, hash, sort/dedupe), link cleaner (strip tracking params), instant calculator, IDE source anchor (file path and line), Touch ID unlock, sensitive-data filter (Luhn for cards, IDs), window-aware pause on password pages, hide panel during screen share, queue mode, Vim keys, typing paste, Siri Shortcuts, CLI, usage stats, migration from Paste/Maccy/CopyClip, LAN sharing with encryption. | Very large surface area can overwhelm beginners.                                                                                                                                          |
| **OneClip** (MIT, 100% SwiftUI)                   | Free "pro-grade" tool                                                                                     | Stack paste (sequential paste, split by line), drag container, JS scripts, OCR, screenshot, translation, AI integrations (local and online), LAN sync, URL scheme API, custom storage location, Touch ID, import/export.                                                                                                                                                                                                                                                                                                                                                             | Feature sprawl; the UI is less beginner-focused; docs mainly Chinese.                                                                                                                     |
| **Clipbara** (macOS 14+, App Store plus free DMG) | Card-style bottom panel, iPhone companion                                                                 | Bottom-of-screen panel that does not steal focus, Pinboards (named collections), Quick Look preview and in-panel text editing, clip queue (paste in order with `⌘V`, no permission needed), URL schemes for Raycast/Alfred/Shortcuts, optional iCloud sync to iPhone, JSON export/import, auto-paste is opt-in (copy-only by default), clear privacy page.                                                                                                                                                                                                                           | Sync only in one build; fewer automation features.                                                                                                                                        |
| **ClipPocket** (macOS 13.5+)                      | Simple smart history                                                                                      | Type detection (URLs, colors, code, files, images), edge-of-screen auto-show, incognito mode, auto-paste option.                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | Basic; no snippets or queue.                                                                                                                                                              |
| **PasteMemo** (macOS 14+, GPL)                    | Smart and automation-heavy                                                                                | Content-type detection with rich previews (link favicon and preview, syntax-highlighted code, color swatches), filter by source app, storage manager (see size, delete by source/type/age), `⌘K` command palette, Paste+Enter for terminals, relay mode (batch paste, split text), rule engine (conditions + actions, webhook), sensitive detection with masking and auto-expiry, paste as file, Shortcuts and Spotlight actions, MCP bridge so AI agents (Claude Code, Cursor) can read/write clipboard.                                                                            | Complex rule engine is not beginner-friendly.                                                                                                                                             |

### 2.2 From general knowledge (**verify on each site before publishing any claim**)

| App                                                            | What it is known for                                                              | Opportunity                                                                                                        |
| -------------------------------------------------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| **Paste** (Apple-design award style, subscription / App Store) | Polished visual timeline of cards, pinboards, iCloud sync across Mac/iPhone/iPad. | Price sensitivity. Users search "paste alternative mac". Offer a one-time or free tier with a similar visual feel. |
| **PastePal**                                                   | Visual clipboard with collections, iCloud sync, Mac and iOS.                      | Compare on simplicity and price.                                                                                   |
| **Raycast** (launcher with built-in clipboard history)         | Fast, extensible; clipboard is one feature among many.                            | Dedicated tool wins on focus: previews, pinboards, privacy controls.                                               |
| **Alfred** (Powerpack clipboard history)                       | Powerful, requires paid add-on and setup.                                         | Easier out-of-the-box flow.                                                                                        |
| **CopyClip**                                                   | Simple menu bar history.                                                          | Add search, images, privacy controls.                                                                              |

### 2.3 Market patterns

1. **Everyone converges on `⇧⌘V` or `⇧⌘C`** plus a search-first panel. Hotkey conflicts are a top support issue, so conflict detection is mandatory.
2. **Auto-paste is the #1 support problem** (Accessibility permission, re-prompts after updates when the signature changes). Best practice: copy-only by default, auto-paste as an explained opt-in, plus a diagnostics screen.
3. **Privacy is now table stakes**: ignored apps, concealed/transient pasteboard types, sensitive-data detection, Touch ID, pause/incognito.
4. **Queue/relay paste** is a standout feature in three of the seven apps.
5. **Automation (rules, transforms, URL schemes, Shortcuts, MCP/AI bridge)** is the power-user battleground, but it risks overwhelming beginners.
6. **Open-source apps lose on polish and onboarding**, and paid apps lose on price. The open lane is a **beginner-friendly app with power features hidden until needed**.

---

## 3. Gap analysis and positioning

| Capability                          | Maccy      | Clipy    | Deck    | OneClip    | Clipbara       | PasteMemo | **ClipDock target**         |
| ----------------------------------- | ---------- | -------- | ------- | ---------- | -------------- | --------- | --------------------------- |
| Search-first panel                  | Yes        | Basic    | Yes     | Yes        | Yes            | Yes       | **Yes**                     |
| Image history and preview           | Basic      | Basic    | Yes     | Yes        | Yes            | Yes       | **Yes**                     |
| Pinboards / collections             | Pin only   | Snippets | Tags    | Pin/fav    | Yes            | Pin       | **Yes**                     |
| Snippets / templates                | No         | Yes      | Yes     | Yes        | Via pinboards  | Via rules | **Yes**                     |
| Queue / relay paste                 | No         | No       | Yes     | Yes        | Yes            | Yes       | **Yes**                     |
| Sensitive-data detection            | Types only | No       | Yes     | Local only | Excluded apps  | Yes       | **Yes**                     |
| Touch ID lock                       | No         | No       | Yes     | Yes        | No             | No        | **Yes**                     |
| OCR                                 | No         | No       | Yes     | Yes        | No             | Yes       | **Yes (v1.1)**              |
| Text transforms / smart actions     | No         | No       | Yes     | Scripts    | No             | Yes       | **Yes, simple (v1.1)**      |
| URL scheme / Shortcuts              | No         | No       | Yes     | Yes        | Yes            | Yes       | **Yes**                     |
| iCloud sync                         | No         | No       | LAN     | LAN        | App Store only | No        | **Pro (v1.2)**              |
| Guided onboarding and Fix-it screen | No         | No       | Partial | No         | FAQ            | Partial   | **Yes (core)**              |
| Beginner mode (hide advanced)       | n/a        | n/a      | No      | No         | Partial        | No        | **Yes (signature feature)** |

**Positioning:** _The clipboard manager anyone can use in 60 seconds, with power features that stay out of the way until you want them._

**Differentiators to build around**

1. **Simple Mode vs Power Mode.** New users see only search, paste, pin. Advanced features (rules, transforms, snippets abbreviations, scripts) appear in Power Mode.
2. **Fix-it diagnostics** built in (permissions, hotkey conflicts, signature re-prompt, capture running).
3. **Safe by default**: sensitive detection, concealed types, password manager ignore list, optional Touch ID, screen-share hiding.
4. **Copy-only by default, auto-paste opt-in**, with a friendly permission walkthrough.
5. **Migration importers** (Maccy, Flycut, Clipy where files are readable, JSON from competitors) to win switchers.
6. **Transparent privacy page** and local-first storage.

---

## 4. Updated feature list

### MVP (v1.0): "Simple Mode"

- **Capture:** text, rich text, links, images, files, colors; dedupe by hash; per-item source app; cap text at 1 MB.
- **Quick panel** on global hotkey (default `⇧⌘V`, with conflict detection and suggested alternatives). Layout option: centered list or bottom card strip.
- **Menu bar icon** (click opens panel; right-click: Pause, Ignore next copy, Settings, Quit). Hideable, with a documented way back in (reopen app opens Settings).
- **Search** (fuzzy) plus filters: All, Text, Links, Images, Files, Code, Pinned; filter by source app and date.
- **Paste actions:** `Enter` paste, `⌥Enter` paste as plain text, `⌘1–9` quick paste, `Space` Quick Look preview, `⌘P` pin, `⌫` delete, `⌘K` action menu.
- **Copy-only default, auto-paste opt-in.** Clear explanation of Accessibility permission.
- **Pinboards:** pinned items plus named collections (for example "Email replies", "Code", "Addresses").
- **Snippets:** title, body, optional abbreviation; separate from history.
- **Queue paste:** turn on queue, copy several items, paste them in order with `⌘V`; split text by line/comma into a queue.
- **Privacy:**
  - Ignored apps (defaults for common password managers).
  - Ignore `org.nspasteboard.ConcealedType`, `TransientType`, `AutoGeneratedType`; custom ignored pasteboard types; option to ignore Universal Clipboard (`com.apple.is-remote-clipboard`).
  - Pause and **ignore next copy**.
  - **Sensitive detection**: credit card numbers (Luhn), government-ID-like numbers, API keys/tokens (common prefixes), private keys; sensitive items are masked and auto-expire (10 min to 7 days, user choice).
  - **Window-aware pause** when the frontmost window looks like a login/password page (best effort, toggle).
  - **Touch ID unlock** for the panel (optional).
  - **Hide panel during screen sharing/recording** (optional).
- **Limits and storage manager:** max items, age, image size; show space used; delete by app, type or age; pinned items exempt.
- **Clear:** one, unpinned, all, on quit.
- **Export/import:** JSON, CSV, text; import from Maccy/Flycut where possible and from ClipDock JSON.
- **Settings** with plain-language descriptions, **Simple/Power Mode** switch, launch at login, appearance, panel position, sounds, language (English plus localization-ready strings).
- **Onboarding (4 screens)** and **Fix-it screen**.
- **URL scheme:** `clipdock://open`, `toggle`, `queue`, `pause`.
- **Menu bar "Recent 5"** submenu for mouse users.

### v1.1: "Smart"

- **OCR** for images (Vision), searchable, background and optional.
- **Smart detection and previews:** link favicon/title, syntax-highlighted code, color swatches, phone/email actions, JSON pretty view.
- **Smart actions** (simple list): format/minify JSON, Base64 encode/decode, URL encode/decode, case change, trim, sort/dedupe lines, strip HTML, extract links, **clean tracking parameters from URLs**.
- **Paste+Enter** (for terminals/chat) and **paste as file** (text to .txt, image to .png).
- **Shortcuts app actions** and Spotlight actions.
- **Source anchor for IDEs** (file path and line when available).
- **Instant calculator** for copied math expressions (toggle).
- **Usage stats** (local only): top apps, time saved estimate.

### v1.2: "Pro"

- **iCloud sync** (CloudKit, end-to-end encrypted, off by default) with iPhone companion; sync pinboards and snippets first.
- **Rules (Power Mode):** condition + action automations, for example "from Safari and a link, clean the URL".
- **Semantic search** (on-device NLEmbedding).
- **Tags/smart categories** and **context-aware ordering** by current app.
- **Local AI/agent bridge (optional):** a local MCP server so tools like Claude Code can search and write clipboard items, with sensitive items excluded and a per-app blocklist.
- Themes, custom panel layouts, Vim-style keys.

### Explicitly not in v1

Cloud accounts, analytics, screenshot/screen recording, translation, built-in AI chat, LAN sharing.

---

## 5. Pricing idea (to validate)

- **Free:** everything in MVP, with history capped at 200 items / 7 days (user can raise to 500 in Settings).
- **Pro (one-time purchase, or low-cost yearly):** unlimited history, sync, rules, semantic search, themes.
- Keep a visible **"Is my data private?"** page in the app and on the website.

---

## 6. Tech stack (updated)

- Swift 5.10+, SwiftUI; AppKit for `NSPanel`, `NSStatusItem`, `NSPasteboard`.
- **macOS 14 Sonoma or later** (Maccy, Deck, Clipbara and PasteMemo all target 14+; this allows SwiftData and Observation). Universal binary.
- Storage: SwiftData or GRDB/SQLite with FTS5. Images as files in Application Support. Optional custom storage location.
- Capture: poll `NSPasteboard.general.changeCount` every 0.4–0.5 s (setting for faster). Read source app from `NSWorkspace`.
- Hotkey: `KeyboardShortcuts` package. Settings hotkey that cannot be removed (Clipy's lock-out protection).
- Paste: pasteboard write, then `CGEvent` `⌘V` (requires Accessibility, opt-in).
- Auth: `LocalAuthentication` for Touch ID.
- OCR: Vision. Semantic search: `NLEmbedding`.
- Login item: `SMAppService`. Updates: Sparkle.
- **Code signing:** use a stable Developer ID certificate in all builds, because Accessibility permission is tied to the code signature and changed signatures force users to re-grant it (competitors document this).
- Distribution: notarized DMG, Homebrew cask, optional Mac App Store (sandboxed) build.
- Localization-ready strings (String Catalog).
- Tests: XCTest for capture, dedupe, retention, search, privacy filters, sensitive detection, queue.

---

## 7. Data model

```
ClipItem
  id: UUID
  type: enum { text, richText, link, image, file, color, code }
  contentText: String?        // searchable
  contentData / filePath      // rich text or image reference
  ocrText: String?
  customTitle: String?
  preview: String
  sourceAppBundleID, sourceAppName
  sourceContext: String?      // e.g. file:line from IDE
  createdAt, lastUsedAt, useCount
  isPinned: Bool
  pinboardID: UUID?
  isSensitive: Bool
  expiresAt: Date?
  hash: String

Pinboard   { id, name, color, order }
Snippet    { id, title, body, abbreviation?, pinboardID? }
Rule       { id, name, conditions[], actions[], isEnabled }   // v1.2
Settings   { mode (simple|power), hotkeys, maxItems, retentionDays,
             ignoredApps[], ignoredPasteboardTypes[], clearOnQuit,
             autoPaste, touchIDLock, hideOnScreenShare, sensitiveExpiry,
             appearance, launchAtLogin, panelLayout, language }
```

---

## 8. User flow

**Onboarding (4 screens, skippable)**

1. Welcome: "Copy once, paste anything."
2. Pasting: choose **Copy only** (no permission) or **Auto-paste** (guides to Accessibility, live green check).
3. Hotkey: pick shortcut, conflict check, "try it now" box.
4. Privacy: password managers ignored, sensitive data protected, data stays on this Mac. Optional Touch ID. Button **Start**.

**Daily use**

```
⌘C anything → hotkey → type to search → Enter (or ⌥Enter for plain text)
```

**Panel layout:** search field, filter chips, list or cards, preview pane (Space), bottom hints bar. Empty states always offer one clear action.

**Fix-it screen** ("Not working?"): checks capture running, Accessibility, hotkey conflicts, signature change after update, password-field hotkey limitation, and offers one-click fixes plus a "Copy diagnostics" button (no clipboard content included).

---

## 9. Design system

### 9.1 Color theme "Clip Blue"

Calm blue accent on neutral surfaces; light and dark tokens meet WCAG AA for text.

| Token           | Light     | Dark      | Use                                    |
| --------------- | --------- | --------- | -------------------------------------- |
| `accent`        | `#3B6CF6` | `#6C8FFF` | Primary buttons, selection, focus ring |
| `accentHover`   | `#2F58D4` | `#8AA6FF` | Hover/pressed                          |
| `accentSoft`    | `#E8EEFE` | `#232C4A` | Selected row, active chip              |
| `onAccent`      | `#FFFFFF` | `#0E1220` | Text on accent                         |
| `background`    | `#F6F7FA` | `#14161B` | Window                                 |
| `surface`       | `#FFFFFF` | `#1E2128` | Panel, cards                           |
| `surfaceRaised` | `#FFFFFF` | `#262A33` | Popovers, hover                        |
| `border`        | `#E2E5EC` | `#2D323C` | Dividers                               |
| `textPrimary`   | `#14171F` | `#ECEEF3` | Main text                              |
| `textSecondary` | `#5B6270` | `#A0A7B5` | Metadata                               |
| `textTertiary`  | `#8A91A0` | `#6F7685` | Placeholder                            |
| `success`       | `#1F9D6B` | `#3DD598` | Granted, saved                         |
| `warning`       | `#D98A00` | `#F5B83D` | Paused, attention                      |
| `danger`        | `#D93C45` | `#FF6B73` | Delete, clear all                      |
| `pin`           | `#E8A317` | `#F5C451` | Pin icon                               |
| `sensitive`     | `#B4234D` | `#FF7A9C` | Masked/sensitive badge                 |
| `queue`         | `#0E8FA3` | `#4FD1E5` | Queue mode highlight                   |

**Item-type tags (icon plus label, never color alone):** Text `#5B6270`/`#A0A7B5`, Link `#0E8FA3`/`#4FD1E5`, Image `#8B5CF6`/`#B39DFF`, Code `#E5701A`/`#FFA45C`, File `#8A6A3F`/`#D2A972`, Color `#D6409F`/`#FF7CC8`.

**Pinboard colors (user pickable):** `#3B6CF6`, `#8B5CF6`, `#D6409F`, `#E5701A`, `#1F9D6B`, `#0E8FA3`, `#E8A317`, `#5B6270`.

```swift
import SwiftUI

extension Color {
    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(dark) : NSColor(light)
        })
    }
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

enum Theme {
    static let accent        = Color(light: Color(hex: 0x3B6CF6), dark: Color(hex: 0x6C8FFF))
    static let accentHover   = Color(light: Color(hex: 0x2F58D4), dark: Color(hex: 0x8AA6FF))
    static let accentSoft    = Color(light: Color(hex: 0xE8EEFE), dark: Color(hex: 0x232C4A))
    static let onAccent      = Color(light: .white,               dark: Color(hex: 0x0E1220))
    static let background    = Color(light: Color(hex: 0xF6F7FA), dark: Color(hex: 0x14161B))
    static let surface       = Color(light: .white,               dark: Color(hex: 0x1E2128))
    static let surfaceRaised = Color(light: .white,               dark: Color(hex: 0x262A33))
    static let border        = Color(light: Color(hex: 0xE2E5EC), dark: Color(hex: 0x2D323C))
    static let textPrimary   = Color(light: Color(hex: 0x14171F), dark: Color(hex: 0xECEEF3))
    static let textSecondary = Color(light: Color(hex: 0x5B6270), dark: Color(hex: 0xA0A7B5))
    static let textTertiary  = Color(light: Color(hex: 0x8A91A0), dark: Color(hex: 0x6F7685))
    static let success       = Color(light: Color(hex: 0x1F9D6B), dark: Color(hex: 0x3DD598))
    static let warning       = Color(light: Color(hex: 0xD98A00), dark: Color(hex: 0xF5B83D))
    static let danger        = Color(light: Color(hex: 0xD93C45), dark: Color(hex: 0xFF6B73))
    static let pin           = Color(light: Color(hex: 0xE8A317), dark: Color(hex: 0xF5C451))
    static let sensitive     = Color(light: Color(hex: 0xB4234D), dark: Color(hex: 0xFF7A9C))
    static let queue         = Color(light: Color(hex: 0x0E8FA3), dark: Color(hex: 0x4FD1E5))
}
```

### 9.2 Type, shape, motion

- SF Pro; SF Mono for code. Row text 13 pt, metadata 11 pt, search 15 pt, titles 15–17 pt semibold.
- Radius: panel 14, cards 10, buttons 8, chips pill. Spacing 4/8/12/16/24. Row height 44 (compact 32).
- Panel 420×520 (list) or full-width bottom strip with 180 pt cards (card layout). Blurred `.regularMaterial`.
- Motion: 120 ms fade/scale; respect Reduce Motion; option to open without animation.
- SF Symbols only. Menu bar: template icon `doc.on.clipboard` with a dot when paused.
- Accessibility: VoiceOver labels, full keyboard navigation, 4.5:1 contrast, text labels with icons.

---

## 10. The prompt to paste into Claude (rewritten)

> Use Claude Code for the full project. Paste everything in the block. Section numbers refer to this document; paste sections 4, 7, 8 and 9 where marked.

```text
You are a senior macOS engineer and product designer. Build a native macOS clipboard manager called "ClipDock" for macOS 14+ (universal binary). Its promise: "The clipboard manager anyone can use in 60 seconds, with power features that stay out of the way until you want them."

PRODUCT RULES
1. Two modes. SIMPLE MODE (default) shows only: search, history list, paste, pin, snippets, settings. POWER MODE (a toggle in Settings) reveals smart actions, rules, abbreviations and advanced privacy options.
2. One obvious flow: copy -> press hotkey -> type to search -> Enter. Everything else is optional.
3. Copy-only by default. Auto-paste is an explained opt-in that needs Accessibility permission.
4. Private by default: local storage, no accounts, no analytics, no network calls in v1 except optional Sparkle update checks (behind a flag).
5. Plain language everywhere. Every setting has a one-line explanation. No raw error codes.
6. Light and fast: idle CPU < 1%, RAM < 100 MB at 10,000 items, panel opens < 150 ms, search < 50 ms at 10,000 items.

STACK
Swift 5.10+, SwiftUI + AppKit (NSPanel non-activating, NSStatusItem, NSPasteboard). Storage: SwiftData or GRDB/SQLite with FTS5; images as files in Application Support (custom location option). Hotkeys: KeyboardShortcuts package. Login item: SMAppService. Auth: LocalAuthentication. Localization-ready (String Catalog). Structure: App/, Core/{Capture,Storage,Paste,Privacy,Queue,Export}, UI/{Panel,Settings,Onboarding,FixIt}, Resources/, Tests/.

MVP FEATURES (build all)
A. Capture: poll NSPasteboard.changeCount every ~0.4 s. Types: text, rich text, link, image, file, color, code. Detect type, store preview, source app bundle ID/name, timestamps. Dedupe by hash (re-copy moves item to top). Truncate text above 1 MB. Re-check that the pasteboard still has content before reading (avoid crashes).
B. Quick panel: floating non-activating NSPanel on a global hotkey (default Shift+Command+V). Two layouts: centered list (420x520) and bottom card strip. Opens near cursor/screen center, closes on Esc, outside click, or after paste. Search field focused on open. Chips: All, Text, Links, Images, Files, Code, Pinned. Filters by source app and date.
C. Keys: Up/Down move, Enter select/paste, Option+Enter paste as plain text, Command+1..9 nth item, Space Quick Look preview (edit text inside preview), Command+P pin, Delete remove, Command+K action menu, Command+, settings, Esc close.
D. Paste engine: write to pasteboard; if auto-paste is enabled and Accessibility is granted, simulate Command+V via CGEvent into the previous app; otherwise just copy and close. Provide plain-text paste, and Paste+Enter (Shift+Enter) for terminals/chat.
E. Pinboards: pinned items plus named, colored collections; move items between them.
F. Snippets: title, body, optional abbreviation (Power Mode); separate tab.
G. Queue paste: toggle queue; copy several items; Command+V pastes them in order; "split text by line/comma" into a queue; visible queue list with progress. Must work without extra permission where possible.
H. Privacy and safety:
   - Ignored apps (defaults: 1Password, Bitwarden, Keychain Access, LastPass, Dashlane, KeePassXC).
   - Always ignore org.nspasteboard.TransientType, ConcealedType, AutoGeneratedType; allow custom ignored pasteboard types; option to ignore com.apple.is-remote-clipboard (Universal Clipboard).
   - Pause, and "ignore next copy" (menu bar with Option held, plus an explicit menu item).
   - Sensitive detection: credit card numbers (Luhn), ID-number patterns, API keys/tokens, private keys. Mask in UI, never include in exports unless the user confirms, auto-expire after a user-chosen time (10 minutes to 7 days).
   - Window-aware pause when the frontmost window title looks like a login/password page (best effort, toggle).
   - Optional Touch ID before opening the panel; optional hide panel during screen sharing/recording.
I. Limits and storage: max items (free default 200, adjustable), keep for N days, max image size; storage manager showing space used with delete by app, type or age; pinned exempt. Cleanup on launch and daily.
J. Clear: one item, unpinned, all (confirm), on quit.
K. Export/import: JSON, CSV, text; import ClipDock JSON and common competitor exports/data where readable (Maccy, Flycut). Never touch the user's original files.
L. Menu bar: template icon; click opens panel; right-click: Pause/Resume, Ignore next copy, Recent 5 submenu, Settings, Check for Updates, Quit. Hideable icon; reopening the app opens Settings so users can never be locked out. Settings hotkey that cannot be removed.
M. Settings: General (mode, hotkeys, launch at login, appearance, panel layout/position), Pasting (copy-only vs auto-paste, plain-text default), History, Privacy, Snippets, Backup, About.
N. Onboarding (4 screens, skippable): Welcome -> Pasting choice with live Accessibility check -> Hotkey with conflict check and "try it" box -> Privacy summary, optional Touch ID, Start.
O. Fix-it screen ("Not working?"): checks capture running, Accessibility, hotkey conflicts, hotkey-in-password-field limitation, and whether the app signature changed after an update; one-click fixes; "Copy diagnostics" (no clipboard content).
P. URL scheme: clipdock://open, toggle, queue, pause.
Q. Empty states with one clear action. Full VoiceOver labels, keyboard navigation, Reduce Motion support.

LATER FEATURES (design the code so these can be added, but do not build now)
v1.1: OCR (Vision), rich previews (link favicon/title, syntax-highlighted code, color swatches), smart actions (JSON format/minify, Base64, URL encode/decode, case, trim, sort/dedupe lines, strip HTML, extract links, clean tracking parameters from URLs), paste as file, Shortcuts/Spotlight actions, IDE source anchor, calculator, local usage stats.
v1.2: iCloud sync (CloudKit, end-to-end encrypted, off by default) and iPhone companion, rules engine, semantic search (NLEmbedding), tags, context-aware ordering, optional local MCP bridge for AI agents (sensitive items excluded), themes.

DESIGN SYSTEM
Implement the Theme enum and tokens exactly as below, with System/Light/Dark, SF Symbols only, SF Mono for code, radius 14/10/8, spacing 4/8/12/16/24, blurred material panel, 120 ms fade/scale (disabled by Reduce Motion). Type tags always show icon plus text label.
[PASTE SECTION 9 (Design system and Swift tokens) HERE]

SIGNING NOTE
Use a stable Developer ID signing identity for all builds, because Accessibility permission is tied to the code signature. Explain in the README how to avoid repeated permission prompts during development.

QUALITY BAR
Unit tests for: dedupe, retention, search, privacy filters, sensitive detection (Luhn, tokens), queue ordering, plain-text conversion, export/import round-trip. Handle huge clipboard content safely. Never store items from ignored apps or concealed/transient types. Comment non-obvious code, keep files small.

DELIVERY PLAN (stop after each step so I can test)
1. Project skeleton, Theme, data model, storage + tests.
2. Capture service + privacy filters + sensitive detection + tests.
3. Menu bar + quick panel UI (list and card layouts), search, filters.
4. Paste engine (copy-only default, opt-in auto-paste, plain-text, Paste+Enter).
5. Pinboards, snippets, queue paste.
6. Settings (Simple/Power Mode), limits, storage manager, clear, export/import.
7. Onboarding + Fix-it diagnostics + URL scheme.
8. Touch ID, screen-share hiding, window-aware pause, polish, accessibility pass, app icon, notarization/DMG/Homebrew instructions.
For each step: list files created/changed, explain how to run and test in one short paragraph, and flag manual Xcode work (signing, entitlements, Info.plist keys, hardened runtime).

Ask at most 5 short clarifying questions only if truly ambiguous; otherwise start step 1.

OUT OF SCOPE FOR v1: cloud accounts, analytics, screenshots/screen recording, translation, built-in AI chat, LAN sharing.
```

---

## 11. Follow-up prompts

**v1.1 Smart pack**

> Add OCR (Vision, background, optional), rich previews (link favicon/title, syntax-highlighted code, color swatches), and a smart-actions menu on each item that only shows actions valid for that type: format/minify JSON, Base64, URL encode/decode, case change, trim, sort/dedupe lines, strip HTML, extract links, clean tracking parameters. Add Shortcuts and Spotlight actions. Keep CPU low and put every feature behind a toggle.

**v1.2 Sync**

> Add optional end-to-end-encrypted CloudKit sync, off by default, starting with pinboards, snippets and non-sensitive items. Respect ignored apps and sensitive flags (never sync sensitive items). Show sync status and conflicts in plain language.

**v1.2 Rules and AI bridge**

> Add a rules engine (conditions: type, source app, target app, regex, length; actions: transform, tag, pin, expire, copy, save to folder). Add an optional local MCP server exposing search, get item, recent apps and write-text tools; exclude sensitive items and respect a per-app blocklist; require explicit user opt-in.

**Polish and performance**

> Review the app against the design system and the quality bar. Test with 10,000 items, many large images, and rapid copies. Report CPU, RAM, open time and search time, then fix regressions.

---

## 12. Release checklist

- [ ] Verify every claim about Paste, PastePal, Raycast, Alfred, Flycut and CopyClip on their official sites before using it on comparison pages (the SEO workbook already says to keep competitor claims factual, dated and trademark-safe).
- [ ] Verify "macOS has no built-in clipboard history list" against the current macOS release before publishing it.
- [ ] Confirm every feature on the planned SEO pages (image history, search, exclude apps, retention limits, export, snippets, sync) exists, or drop the page.
- [ ] Stable Developer ID signing, hardened runtime, notarized DMG, Homebrew cask, optional Mac App Store build.
- [ ] Privacy policy matches reality (local storage, no network calls except optional update checks and optional iCloud sync).
- [ ] Beware of fake download sites: register your official domain early and publish checksums (Maccy's README warns about malware sites impersonating it).
- [ ] Test on a clean Mac: onboarding, permissions, signature change after update, hotkey conflicts, password-field hotkeys, ignored apps, sensitive detection, large images, Light/Dark/Increase Contrast, VoiceOver.
- [ ] Write the help pages "Does Mac have clipboard history?" and "Clipboard history not working" to match the in-app Fix-it screen.
