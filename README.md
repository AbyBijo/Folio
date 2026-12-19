# Folio — PDF Studio

Offline Flutter Android document studio: write in English and
Malayalam, design with editorial themes, preview paginated pages with
an illustrated cover, and export a searchable PDF with embedded fonts.

- Application ID: `com.abybijo.folio` (debug: `com.abybijo.folio.dev`)
- Version: 1.4.0
- Reference interface: `reference/Folio.html`
- Feature parity and honest gaps: `docs/parity.md`
- Release signing: `docs/signing.md`

## 1.4.0 — Writing studio

- Text sheet rebuilt as Insert / Format / Tools (Docs/Word-familiar,
  Folio glass style, short labels, no explanation text): H1/H2/H3,
  quote, bullet/numbered lists, page/section/chapter breaks;
  bold/italic/underline/strikethrough/highlight, per-block alignment,
  text colour and size — all rendering in Preview, printable PDF and
  searchable PDF, Malayalam included. Markup: `###`, `1.`, `---`
  page, `===` section, `***` chapter, `@center ` alignment,
  `++underline++`, `~~strike~~`, `==highlight==`,
  `{color:#RRGGBB|text}`, `{size:1.25|text}` (nesting supported,
  old documents unchanged).
- Find & replace with live count, next/previous, in-editor
  highlighting, match-case and whole-word; Replace, Remove,
  Add before and Add after — each as One, All, or All except the
  matches you skip. One undo per bulk action, result message.
- Chapters panel (jump, rename, reorder, start-on-new-page) and
  outline; block tools (move, duplicate, delete, split, merge);
  focus mode and typewriter scrolling. Typing undo is coalesced and
  pagination caching no longer copies the whole body per rebuild,
  so large books stay smooth.
- Preview: tap the page indicator to jump to any page (type or
  slider). Saving/Saved now sits under the project title.
- First launch: onboarding, then a spotlight tour over the real
  Library options, a "You're all caught up" moment, then theme
  choice (System / Dark / White). Replayable from Settings.
- Settings grouped Appearance / Writing / Export / Accessibility /
  Utility — accent colour, app text size, reduce blur; default
  template, autosave + delay, focus/typewriter/Markdown defaults;
  export quality, default export (tap Export to run it), default
  page size/margin, filename pattern; larger text, high contrast,
  reduce motion/transparency, larger touch targets, haptics;
  storage, clear cache, back up / restore everything, replay
  tour/onboarding. Every control works and persists.
- About page (logo, features, version) with About Developer moved
  into it — and something happens if you tap the logo too much.

## Phase 1 (this build)

Library with search/new/import/duplicate/delete, Write + Preview
editor with undo/redo and autosave, Text/Design/Page/Cover/Details
inspector sheets matching the reference, 4 themes, Lora + DM Sans +
Noto Serif/Sans Malayalam (SIL OFL 1.1, extracted from the reference
and converted WOFF -> TTF), TXT/MD import (UTF-8/UTF-16),
`.folio.json` backup/restore, searchable PDF + TXT + backup export
via Android save/share sheets. No account, no network, no storage
permission (Storage Access Framework only).

## Phase 2 (this build, 1.1.0)

Malayalam-safe PDF export (default renders pages with Flutter's text
engine, exactly like Preview; searchable-text PDF remains as a labelled
option), cover photo editor inside each project's Cover section
(upload, full-background/lower-half, scale, X/Y, crop, overlay, drag
to reposition), custom TTF/OTF font import, **bold**/*italic*/links,
templates + presets, favourites/folders/trash, print via Android
PrintManager, full-page Settings, English/Malayalam UI, glass
Apple-style surfaces and motion, single-icon splash.
Phase 3: Edit PDF workspace. See `docs/parity.md`.

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug     # Folio-dev.apk in CI artifacts
```

Toolchain pins: Flutter 3.50.3, Dart 3.14.3, JDK 17, AGP 9.3.1,
Gradle 9.5.0, Kotlin 2.4.20, compileSdk/targetSdk 37, minSdk 24.
`pubspec.lock` is committed after the first CI `pub get` (it cannot be
generated without a Flutter SDK); dependency versions are pinned
exactly in `pubspec.yaml` meanwhile.

CI (`.github/workflows/ci.yml`) analyzes, tests and uploads
`Folio-dev.apk` + `Folio-release-test.apk` on every push/PR to `main`. Release
(`.github/workflows/release.yml`) needs the `android-release`
environment secrets described in `docs/signing.md` and never falls
back to debug signing.

## License

License to be decided by the owner - no LICENSE file yet, so default
copyright applies despite this being a public repository. Bundled
fonts are SIL Open Font License 1.1; see `assets/fonts/licenses/`.

**v1.1.1 UI refinement:** clearer Liquid Glass (low blur, specular rim, no muddy grey), normalised sheet spacing (28 top radius, drag handle, heading inset 24 clear of the curve, 24 content padding), floating pill editor nav with animated selected capsule, soft Write/Preview capsule, squircle library cards and Settings sections. Exact-look PDF is the default export; searchable PDF remains a labelled option.


## Phase 3 (1.2.0) + export fix

Export/Print now show progress, never fail silently, and fall back to
the searchable exporter (with a message) if exact page rendering
fails. Cover photo upload/editing is gated behind Include cover.

Edit PDF: Library → Open PDF opens any PDF with Android's framework
PdfRenderer (no new dependency): zoom/pan, thumbnails, page
reorder/rotate/delete on a working copy, freehand + highlight
annotations (persisted in a local sidecar keyed by file name+size),
and Save/Share edited PDF. Edited exports are page images, labelled
as such in the UI. Not included: text search/extraction, forms, OCR,
redaction, true text replacement — PdfRenderer exposes no text and
those need a full PDF engine; no fake controls are shown for them.


## 1.3.5

- Measured pagination: TextPainter layout with line splitting and a
  reserved footer zone — no half-cut lines under the footer divider,
  in Preview, printable PDF and searchable PDF.
- Export filenames keep Malayalam titles (only path-illegal
  characters removed); Untitled stays `Untitled.pdf`.
- Library thumbnails show the actual first page (cover or page 1);
  `Aa` only for completely empty documents.
- About Developer: abybijo.web.app + Buy Me a Coffee.
- Language switch shows a blur overlay with "Changing language" in
  both languages.
- Cover sheet opens at half height over the preview and only expands
  when dragged.
- Settings → Export quality: 150/200/300/400 DPI for printable PDF,
  print and Edit-PDF export (default 200; searchable PDF is vector).
- Micro-interactions throughout (press-scale, favourite-star pop,
  trash/restore slide-out, sliding capsule selectors, slider thumb
  feedback, success-check messages, directional page turns,
  thumbnail fade-ins; all transform/opacity, reduced-motion aware).
  Theme change in Settings uses the same blur overlay as language
  change ("Light/Dark/System mode", localised) with the theme
  applying mid-blur and colours gliding via AnimatedTheme.
- APK size: release builds now use R8 minification + resource
  shrinking (`android/app/proguard-rules.pro`). Audit: bundled
  fonts total ~0.8 MB (all used, Malayalam included), the HTML
  reference in `reference/` is NOT bundled as an asset, and the
  only dependency is the pure-Dart `pdf` package — so the bulk of
  a universal APK is the Flutter engine shipped for several ABIs.
  The CI workflow therefore builds a split-per-ABI (arm64) release
  APK for testing; that is the big saving, with no feature removed.

## 1.3.0

- Complete standard-Malayalam UI translation: every label, dialog,
  menu and message is routed through `lib/ui_strings.dart`
  (EN/ML key parity enforced by test). Document content is unchanged.
- Text inspector → **Upload from file**: TXT/Markdown/JSON/CSV/logs/
  code text, DOCX (manual ZIP + `word/document.xml`, no new
  dependency) and best-effort PDF text extraction (Tj/TJ in
  FlateDecode streams), with Append/Replace choice. Scanned or
  encoded PDFs with no readable text offer Edit PDF instead; legacy
  binary `.doc` is honestly unsupported with a clear message.
- Trash → **Empty trash** with count + confirmation.
- Standardized export menu: Export as printable PDF, Export as
  searchable PDF, Print (phone print dialog), Export as template
  (saves design in-app + `.folio.json` template file), Export TXT,
  Back up project.
- Export/print/Edit-PDF export show **Rendering page X of Y** with a
  progress bar instead of a bare spinner.
- Save fix: exact MIME + matching extension (no more `.bin`),
  all bytes written/flushed/closed and verified against the
  provider's stored size before success is reported; cancelling the
  picker writes nothing and says so.
- Animated 3-page first-run onboarding (shown once, replayable from
  Settings, reduced-motion aware, transform/opacity only).
- Settings → About Developer (Aby Bijo, abybijo.com,
  github.com/AbyBijo) with tappable links via native intent and
  long-press copy.
