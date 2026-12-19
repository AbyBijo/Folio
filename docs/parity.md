# Folio parity: HTML reference -> Flutter

Reference preserved at `reference/Folio.html`. Phase 1 matched the reference; Phase 2 (1.1.0) added the items below.
Later phases are listed honestly as gaps, not faked.

| Reference feature | Flutter implementation | Test / status |
|---|---|---|
| Folded orange F logo | `FolioLogo` CustomPainter, same polygons | Widget smoke |
| Sample "The Quiet Hours" (EN+ML) | Seeded once, `seeded` flag in meta, never recreated | Unit: sample content |
| Text panel (body, insert, counts) | Write mode + Text sheet (insert #/>/-/---, syntax toggle, word/char count) | Unit: parseBlocks, wordCount |
| Markdown shortcuts # ## > - --- | `parseBlocks` in preview + PDF | Unit |
| Design: 4 themes exact palettes | `folioThemes` Editorial/Midnight/Botanical/Modern | Unit: palettes |
| Body/heading font, Malayalam serif/sans | Lora/DM + Mali/Mala fallback | Manual on device |
| Size/leading/gap/scale/alignment | Sliders + dropdown, live in preview | Manual |
| Paper/ink/accent colours + contrast | Swatches + custom HEX + WCAG ratio | Unit: contrastRatio |
| Page: A4/A5/Letter/Legal/Book/Phone, orientation, margins | Exact pt sizes from reference | Unit: pageSizes |
| Cover: toggle, Mountains/Plain, title/sub/author, size, position | CustomPainter mountains/sun/birds in preview + PDF vector paths | Manual visual |
| Cover photo artwork | **Phase 2**: upload in Cover section, full/lower placement, scale, X/Y, crop, overlay, drag; data-URL in backup | Unit: field round-trip; manual visual |
| Details: header/footer {title}/{author}/{page}/{pages}, numbers, start, rule, foot size | Implemented in preview + PDF | Unit: substituteTemplate |
| Files: list/new/duplicate/delete | Library screen with search | Widget smoke |
| Import TXT/MD/CSV/logs, UTF-8/UTF-16 | SAF picker, `decodeTextBytes` BOM handling | Unit: UTF-16 LE/BE |
| Paste text / shared text | Android SEND text/plain intent creates document | Manual on device |
| .folio.json backup/restore {folio:1,doc,fonts} | Export + restore, tolerant defaults from reference `base` | Unit: round-trip |
| Custom font import | **Phase 2**: TTF/OTF via SAF, FontLoader, persisted, Design picker, backup fonts base64 | Unit: backup fonts; manual |
| IndexedDB autosave | App-private JSON per doc, debounced 550 ms, Saved/Saving/Unsaved | Manual |
| Page preview, counter, zoom | Preview mode, prev/next, 50-300% zoom, fit via % tap | Manual |
| Export PDF | **Phase 2 default**: exact-look page-render PDF (Malayalam-safe) + labelled searchable-text option | Manual: Malayalam visual + copy in searchable mode |
| Malayalam in PDF | Default export shapes via Flutter engine (matches Preview); searchable mode may not shape, labelled in UI | Manual on device |
| Print | **Phase 2**: Android PrintManager via native channel | Manual on device |
| Edit existing PDF | **Phase 3 (1.2.0)**: Open PDF via Android PdfRenderer, zoom/pan, thumbnails, reorder/rotate/delete working copy, draw/highlight annotations persisted locally, Save/Share edited PDF as labelled page images | Unit: page ops + stroke JSON; manual device |
| Rich text/templates/library/i18n | **Phase 2**: **bold**/*italic*/links, presets + saved templates, favourites/folders/trash, EN/ML UI toggle. Tables/inline images/ARB: still gap | Unit: inline parsing |

## Malayalam shaping note

Phase 1 exported searchable PDF via the pure-Dart `pdf` package, which
has no complex-script shaping: Malayalam showed as crossed boxes on
device (user report 2026-12-18). Phase 2 default export renders each
page with Flutter's text engine (`lib/page_render.dart`, shared with
Preview) at 2.5x and embeds page images, so Malayalam conjuncts shape
exactly as previewed. Trade-off: default PDF text is not selectable;
the searchable-text option remains, labelled that Malayalam may not
shape there. Exact-look PDFs are larger (page images).

## Toolchain (Phase 1 pins)

Flutter 3.50.3 / Dart 3.14.3, JDK 17, AGP 9.3.1, Gradle 9.5.0,
Kotlin 2.4.20, compileSdk/targetSdk 37, minSdk 24.
Only dependency: `pdf 3.13.1` (pure Dart). File picking/saving/sharing
are native SAF code, so no plugin AGP-compatibility risk.

**v1.1.1 UI refinement:** clearer Liquid Glass (low blur, specular rim, no muddy grey), normalised sheet spacing (28 top radius, drag handle, heading inset 24 clear of the curve, 24 content padding), floating pill editor nav with animated selected capsule, soft Write/Preview capsule, squircle library cards and Settings sections. Exact-look PDF is the default export; searchable PDF remains a labelled option.


**Phase 3 gaps (honest):** text search/extraction, form filling, OCR,
redaction, encryption and true text replacement are NOT included.
Android PdfRenderer renders pages but exposes no text layer; faking
search or redaction would be unsafe. Edited-PDF export flattens pages
to images, so text in the edited copy is not selectable.
Export/Print (1.2.0): progress dialog, exact-render fallback to
searchable PDF with a user message, print result checked. Cover photo
controls are disabled until Include cover is on; the photo is retained
when toggling cover off/on.


**1.3.0:** complete EN/ML UI strings with parity test; Text →
Upload from file (text/Markdown/JSON, DOCX via manual ZIP parse,
best-effort PDF Tj/TJ extraction with Edit-PDF fallback, `.doc`
unsupported honestly); Empty trash; standardized export names;
page-count export progress; SAF save MIME/extension + write-verify
fix (`.bin`/partial-save bug); animated onboarding shown once +
Settings replay; About Developer section. PDF loading/password
behaviour unchanged from 1.2.0.

**1.3.5:** measured TextPainter pagination with line-split
continuations and reserved footer zone (preview/printable/searchable
consistent, cached); Unicode-safe export filenames; real first-page
library thumbnails; About Developer website abybijo.web.app + Buy Me
a Coffee; blur language-change overlay (both languages, no glow);
Cover sheet half-height snap over preview; Settings export quality
150/200/300/400 DPI applied to printable PDF, print and Edit-PDF
export, capped for phone memory.
Micro-interactions + theme blur overlay added in 1.3.5 (press-scale, star pop, slide-out trash/restore, capsule selectors, slider feedback, success check, page-turn slide, thumbnail fade; reduced-motion aware). Release R8 minify + shrinkResources enabled; fonts ~0.8 MB total, reference HTML not bundled; universal-APK bulk is multi-ABI Flutter engine, addressed by CI split-per-ABI arm64 release build.

**1.4.0:** Writing studio in the Text sheet (Insert/Format/Tools):
H1–H3, quote, bullet/numbered lists, page (`---`) / section (`===`) /
chapter (`***`) breaks with ornaments opening the new page,
per-block alignment (`@left/@center/@right ` prefix), underline
(`++…++`), strikethrough (`~~…~~`), highlight (`==…==`), inline
colour (`{color:#RRGGBB|…}`) and size (`{size:1.25|…}`), nested
inline parsing; all render in Preview + printable PDF, and in
searchable PDF (one decoration only there: underline wins over
strikethrough when both are set — exact-look PDF shows both).
Find & replace/remove/add-before/add-after (one/all/all-except,
case/whole-word, in-editor highlight, one undo per bulk action),
chapters (jump/rename/reorder/new-page), outline, block tools,
focus mode, typewriter scrolling; undo coalescing + hash pagination
cache for large documents. Preview jump-to-page; save status under
the title; blur overlay is two small lines, no icon, no underline.
First launch: onboarding → spotlight tour on real Library options →
"You’re all caught up" → System/Dark/White theme choice, replayable
in Settings. Settings grouped Appearance/Writing/Export/
Accessibility/Utility with persisted, working controls only
(accent, app text size, reduce blur; default template, autosave +
delay, focus/typewriter/Markdown defaults; DPI, default export,
default page size/margin, filename pattern; larger text, high
contrast, reduce motion/transparency, touch targets, haptics;
storage, clear cache — temp files only, never documents — whole-
library backup/restore as copies, replay tour/onboarding). About
page with centred logo, features, version and About Developer;
6+ logo taps open a pulsing-logo easter egg with radial rings.
Not faked list unchanged: PDF text search/forms/OCR/redaction/
encryption/true text replacement remain absent; edited-PDF export
is labelled page images; searchable Malayalam may not shape.
