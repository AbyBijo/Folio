# Folio — PDF Studio

Offline Flutter Android document studio: write in English and
Malayalam, design with editorial themes, preview paginated pages with
an illustrated cover, and export a searchable PDF with embedded fonts.

- Application ID: `com.abybijo.folio` (debug: `com.abybijo.folio.dev`)
- Version: 1.0.0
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

Phase 2: rich editing depth, templates, cover photo, custom fonts,
Malayalam PDF shaping verification. Phase 3: Edit PDF workspace.
See `docs/parity.md` - nothing unimplemented is shown as a control.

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
`Folio-dev.apk` on every push/PR to `main`. Release
(`.github/workflows/release.yml`) needs the `android-release`
environment secrets described in `docs/signing.md` and never falls
back to debug signing.

## License

License to be decided by the owner - no LICENSE file yet, so default
copyright applies despite this being a public repository. Bundled
fonts are SIL Open Font License 1.1; see `assets/fonts/licenses/`.
