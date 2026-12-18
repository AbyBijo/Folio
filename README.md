# Folio — PDF Studio

Offline Flutter Android document studio: write in English and
Malayalam, design with editorial themes, preview paginated pages with
an illustrated cover, and export a searchable PDF with embedded fonts.

- Application ID: `com.abybijo.folio` (debug: `com.abybijo.folio.dev`)
- Version: 1.2.0
- Reference interface: `reference/Folio.html`
- Feature parity and honest gaps: `docs/parity.md`
- Release signing: `docs/signing.md`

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
