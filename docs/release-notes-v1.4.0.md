# Folio v1.4.0 — first release

**Write beautifully. Publish as PDF. English and Malayalam, fully offline.**

Folio is a quiet, offline PDF studio for Android. Write a book, essay,
notes or journal, design its cover and pages, preview exactly how it
will look, and export a polished PDF. No account, no cloud, no
tracking — your documents never leave your phone unless you share them.

Website: https://abybijo.github.io/Folio/

## Which APK should I download?

| APK | Signing | Who it is for |
|---|---|---|
| **Folio-phone-arm64.apk** | Release-signed | **Recommended.** Smallest download; for arm64 phones, which is nearly every modern Android phone. |
| Folio-universal.apk | Release-signed | All CPU architectures in one file. Use this if the arm64 build will not install. |
| Folio-release-test.apk | Debug-signed test build | Release-mode performance for testing only. Cannot update over (or be updated by) the signed builds. |
| Folio-dev.apk | Debug build | Development build; installs beside the release app. |

`sha256sums.txt` contains SHA-256 checksums for all four APKs.
The source code archives below are added automatically by GitHub.

Install: download the APK, open it, allow installs from your
browser/file manager when Android asks, and follow the first-launch
tour. Future signed releases install over this one and keep your
documents.

## Highlights

- **Writing studio** — Find & replace / remove / add before / add
  after (one, all, or all except the matches you skip), chapters,
  outline, block tools, focus mode and typewriter scrolling.
- **Formatting** — headings, lists, bold/italic/underline/
  strikethrough/highlight, alignment, colour and size, with Markdown
  shortcuts; four editorial themes, custom fonts, templates, cover
  editor with your own photo.
- **PDF** — printable PDF rendered exactly as previewed (150–400
  DPI), searchable PDF with embedded fonts, print, TXT/template/
  backup export, and an Edit PDF workspace (reorder, rotate, delete,
  draw, highlight).
- **Malayalam** — full English/Malayalam interface and correct
  Malayalam shaping in Preview and the default PDF export; Malayalam
  titles kept in filenames.
- **Private by design** — fully offline, no account, no analytics;
  documents live only on your phone, with whole-library
  backup/restore in Settings.
- **First launch** — onboarding, a spotlight tour, a "You're all
  caught up" moment, and your choice of System, Dark or White theme.
  Accessibility settings included. Don't unnecessarily tap the
  logo 😈

## Honest limitations

No OCR, PDF form filling, redaction, encryption/password protection,
or text search inside existing PDFs. Edited-PDF exports are labelled
page images, so their text is not selectable. The default printable
PDF is page images too (that is what makes Malayalam shaping exact);
use the searchable PDF for selectable text, noting Malayalam may not
shape correctly there. Legacy `.doc` import is not supported; DOCX is.

---

Built by **Aby Bijo** — https://abybijo.web.app ·
https://github.com/AbyBijo · https://www.buymeacoffee.com/AbyBijo
