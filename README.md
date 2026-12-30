<div align="center">

<img src="docs/logo.png" alt="Folio logo" width="112" height="112">

# Folio — PDF Studio

**Write beautifully. Publish as PDF. English and Malayalam, fully offline.**

Folio is a quiet, offline document studio for Android: write a book,
essay, notes or journal, design its cover and pages, preview exactly
how it will look, and export a polished PDF — no account, no cloud,
no tracking. Your documents never leave your phone unless you share
them.

[![Latest release](https://img.shields.io/github/v/release/AbyBijo/Folio?label=release&color=ED5325)](https://github.com/AbyBijo/Folio/releases/latest)
[![Platform](https://img.shields.io/badge/platform-Android-ED5325)](#download)
[![Flutter](https://img.shields.io/badge/Flutter-3.50.3-02569B)](https://flutter.dev)
[![Malayalam](https://img.shields.io/badge/Malayalam-supported-ED5325)](#malayalam)
[![Offline](https://img.shields.io/badge/offline-no%20account-2E7D32)](#privacy)
[![License: AGPL-3.0](https://img.shields.io/badge/license-AGPL--3.0-ED5325)](LICENSE)

[Website](https://abybijo.github.io/Folio/) · [Download](#download) ·
[Features](#features) · [Screenshots](#screenshots) ·
[Build from source](#build-from-source) · [Limitations](#honest-limitations)

</div>

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/library.jpg" alt="Library" width="180"><br><sub>Library</sub></td>
    <td align="center"><img src="docs/screenshots/write.jpg" alt="Write" width="180"><br><sub>Write</sub></td>
    <td align="center"><img src="docs/screenshots/text.jpg" alt="Text and formatting tools" width="180"><br><sub>Text tools</sub></td>
    <td align="center"><img src="docs/screenshots/preview.jpg" alt="Preview" width="180"><br><sub>Preview</sub></td>
    <td align="center"><img src="docs/screenshots/design.jpg" alt="Design themes and fonts" width="180"><br><sub>Design</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/cover.jpg" alt="Cover editor" width="180"><br><sub>Cover</sub></td>
    <td align="center"><img src="docs/screenshots/export.jpg" alt="Export menu" width="180"><br><sub>Export</sub></td>
    <td align="center"><img src="docs/screenshots/pdf-editor.jpg" alt="Edit PDF with draw tools" width="180"><br><sub>Edit PDF</sub></td>
    <td align="center"><img src="docs/screenshots/settings.jpg" alt="Settings" width="180"><br><sub>Settings</sub></td>
    <td align="center"><img src="docs/screenshots/about.jpg" alt="About Folio" width="180"><br><sub>About</sub></td>
  </tr>
</table>

## Download

> **v1.5.0 is in development** (Tools Edition, not yet released).
> The download below is the current public release, v1.4.0. Note:
> from v1.5.0 the application ID changes to `com.folio.app`, so it
> will install beside v1.4.0 rather than updating over it — export
> all data from the old app and import it in the new one.

Get the latest build from
[GitHub Releases](https://github.com/AbyBijo/Folio/releases/latest).
Four APKs are published with every release, plus `sha256sums.txt`:

| APK | Signing | Who it is for |
|---|---|---|
| [**Folio-phone-arm64.apk**](https://github.com/AbyBijo/Folio/releases/latest/download/Folio-phone-arm64.apk) | Release-signed | **Recommended.** Smallest download; for arm64 phones, which is nearly every modern Android phone. |
| [Folio-universal.apk](https://github.com/AbyBijo/Folio/releases/latest/download/Folio-universal.apk) | Release-signed | All CPU architectures in one file. Use this if the arm64 build will not install on your device. |
| [Folio-release-test.apk](https://github.com/AbyBijo/Folio/releases/latest/download/Folio-release-test.apk) | Debug-signed test build | Release-mode performance for testing only. Not for everyday use; it cannot update over (or be updated by) the signed builds. |
| [Folio-dev.apk](https://github.com/AbyBijo/Folio/releases/latest/download/Folio-dev.apk) | Debug build | Development build. Installs beside the release app as `com.folio.app.dev`. |

The source code archives (`.zip` / `.tar.gz`) on each release are
added automatically by GitHub.

### Install

1. Download **Folio-phone-arm64.apk** (or the universal build if your
   phone is not arm64).
2. Open the file and allow your browser/file manager to install apps
   when Android asks.
3. Install, open Folio, and follow the short first-launch tour.

To update later, install the newer signed APK over the old one — your
documents stay. Switching between the signed builds and the
debug-signed test build requires uninstalling first, because Android
will not replace an app with one signed by a different key; back up
your projects from Settings before doing that.

Verify a download against `sha256sums.txt` from the same release:

```bash
sha256sum -c sha256sums.txt
```

## Features

### Writing

- A calm Write mode with autosave, undo/redo and a live
  Saving/Saved indicator under the project title.
- **Find & replace** with live match count, next/previous and
  in-editor highlighting — Replace, Remove, Add before and Add after,
  each as **One**, **All**, or **All except** the matches you skip.
  Match-case and whole-word options; one undo per bulk action.
- Page, section and chapter breaks; a chapters panel (jump, rename,
  reorder, start on a new page) and an outline for long documents.
- Block tools: move, duplicate, delete, split and merge paragraphs.
- Focus mode and typewriter scrolling; large books stay smooth.
- Import text from TXT, Markdown, JSON and other text files, DOCX,
  and best-effort text extraction from PDFs; append or replace.

### Formatting

- A Docs/Word-familiar toolbar in Folio's own style: headings
  (H1–H3), quote, bullet and numbered lists, bold, italic, underline,
  strikethrough, highlight, alignment, text colour and size.
- Markdown shortcuts for everything, e.g. `#` headings, `**bold**`,
  `---` page break, `===` section break, `***` chapter break.
- Four editorial themes (Editorial, Midnight, Botanical, Modern),
  Lora and DM Sans, custom TTF/OTF font import, templates and
  presets, paper sizes, margins, headers, footers and page numbers.
- Cover editor: built-in artwork or your own photo, with placement,
  scale, crop and overlay controls.
- Preview with measured pagination — no half-cut lines — and
  jump-to-page.

### Tools (v1.5.0, in development)

Bottom navigation: **Home · Tools · Settings**. The Tools tab is a
searchable grid of square tiles in pinned categories, with Quick
(long-press), Frequent (earned after repeated use) and Favourites
(star) stashes. Phase 1 tools, all real and offline: Merge PDFs,
Split PDF, Extract pages, Compress PDF, Images to PDF, PDF to
images, Page numbers, Watermark and Edit PDF — plus Open-with-Folio
from Files/WhatsApp. PDF-to-PDF outputs are page images (labelled in
the app), originals are never modified, and outputs can go to a
chosen folder. Settings is rebuilt as a searchable menu of groups,
each with its own page.

### PDF

- **Printable PDF** (default): pages rendered exactly as previewed,
  so Malayalam and every design detail look right. Export quality is
  selectable (150/200/300/400 DPI).
- **Searchable PDF**: real, selectable text with embedded fonts.
- Print through the Android print dialog; export TXT, a reusable
  template, or a `.folio.json` project backup.
- **Edit PDF**: open an existing PDF, zoom and pan, reorder, rotate
  or delete pages, draw and highlight annotations, then save or share
  the edited copy.

### Malayalam

- Full English/Malayalam interface, switchable in Settings.
- Noto Serif and Noto Sans Malayalam with correct conjunct shaping
  in Preview and in the default printable PDF — what you see is what
  the PDF shows.
- Malayalam document titles are kept in exported filenames.

### Privacy

- Fully offline. No account, no ads, no analytics, no network use.
- Documents are stored only in the app's private storage on your
  phone. Files are picked and saved through Android's Storage Access
  Framework, so Folio needs no broad storage permission.
- Back up or restore everything from Settings whenever you like.

### And more

- Library with search, favourites, folders, trash and real first-page
  thumbnails.
- First launch: onboarding, a spotlight tour of the real options, a
  "You're all caught up" moment, then your choice of System, Dark or
  White theme.
- Settings for appearance, writing, export, tools, accessibility
  (larger text, high contrast, reduce motion/transparency, larger
  touch targets, haptics), storage & backup, and about — each group
  its own page, with search and live summaries.
- An About page with the developer's links — and something happens
  if you tap the logo too much. Don't unnecessarily tap the logo 😈

## Honest limitations

Folio does not fake features it does not have:

- No OCR, no PDF form filling, no redaction, no encryption or
  password protection, and no text search inside existing PDFs.
  Android's built-in PDF renderer exposes page images, not a text
  layer, so these would need a full PDF engine.
- Edited-PDF exports are page images, so text in the edited copy is
  not selectable. The app labels this clearly.
- The default printable PDF is also page images (that is what makes
  Malayalam shaping exact); use the searchable PDF when selectable
  text matters more. Malayalam may not shape correctly in the
  searchable export, and the app says so.
- Legacy binary `.doc` files cannot be imported; DOCX can.

Feature-by-feature status lives in [`docs/parity.md`](docs/parity.md).

## Build from source

Toolchain pins: Flutter 3.50.3, Dart 3.14.3, JDK 17, AGP 9.3.1,
Gradle 9.5.0, Kotlin 2.4.20, compileSdk/targetSdk 37, minSdk 24
(Android 7.0+). The only pub dependency is the pure-Dart
[`pdf`](https://pub.dev/packages/pdf) package; file picking, saving,
sharing and printing are native Kotlin over MethodChannels.

```bash
git clone https://github.com/AbyBijo/Folio.git
cd Folio
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build apk --debug     # development build (.dev app id)
```

CI (`.github/workflows/ci.yml`) analyzes, tests and builds one
standalone arm64-v8a release-mode test artifact
(`Folio-phone-arm64`) on every push to `main` during v1.5.0
development.

### Signing

Production releases are signed with a private release key that is
never committed to this repository. The release workflow
(`.github/workflows/release.yml`, on a `v*` tag or manual dispatch)
reads it from the `android-release` GitHub Environment secrets,
builds the signed arm64 and universal APKs alongside the test and
debug builds, and publishes them to a GitHub Release with checksums.
It fails immediately if a secret is missing — a release build never
falls back to debug signing. See [`docs/signing.md`](docs/signing.md)
for the full setup.

Application ID: `com.folio.app` (debug: `com.folio.app.dev`).

## About the developer

Folio is built by **Aby Bijo**.

- Website: [abybijo.web.app](https://abybijo.web.app)
- GitHub: [github.com/AbyBijo](https://github.com/AbyBijo)
- Support: [buymeacoffee.com/AbyBijo](https://www.buymeacoffee.com/AbyBijo)

## Contributors

Folio is created and maintained by **Aby Bijo**. Everyone who
improves it is credited in GitHub's
[Contributors chart](https://github.com/AbyBijo/Folio/graphs/contributors)
and here:

- Aby Bijo — creator and maintainer

## License

Folio is free and open source under the
[GNU Affero General Public License v3.0](LICENSE) (AGPL-3.0).
Copyright © 2026 Aby Bijo.

Anyone may use, study, share and improve Folio. If you distribute
it, a modified version, or run it as a service, you must keep the
copyright and licence notices, credit the original project and
Aby Bijo, and publish your complete source code under AGPL-3.0.

Bundled fonts are under the SIL Open Font License 1.1; see
`assets/fonts/licenses/`.
