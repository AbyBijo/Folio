# Folio parity: HTML reference -> Flutter

Reference preserved at `reference/Folio.html`. Phase 1 is the Create
workspace matching the reference interface. Later phases are listed
honestly as gaps, not faked with placeholder controls.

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
| Cover photo artwork | **Deferred (Phase 2)** - photo import not in Phase 1; imported Photo docs map to Mountains | Gap, documented |
| Details: header/footer {title}/{author}/{page}/{pages}, numbers, start, rule, foot size | Implemented in preview + PDF | Unit: substituteTemplate |
| Files: list/new/duplicate/delete | Library screen with search | Widget smoke |
| Import TXT/MD/CSV/logs, UTF-8/UTF-16 | SAF picker, `decodeTextBytes` BOM handling | Unit: UTF-16 LE/BE |
| Paste text / shared text | Android SEND text/plain intent creates document | Manual on device |
| .folio.json backup/restore {folio:1,doc,fonts} | Export + restore, tolerant defaults from reference `base` | Unit: round-trip |
| Custom font import (TTF/OTF/WOFF) | **Deferred (Phase 2)** - fonts array exported empty; restore ignores custom fonts and falls back to Lora/DM | Gap, documented |
| IndexedDB autosave | App-private JSON per doc, debounced 550 ms, Saved/Saving/Unsaved | Manual |
| Page preview, counter, zoom | Preview mode, prev/next, 50-300% zoom, fit via % tap | Manual |
| Export PDF (reference: rasterised image PDF) | **Improved**: searchable PDF, embedded TTF fonts, themed pages, cover, headers/footers | Manual: open + copy text |
| Malayalam in PDF | Noto Serif/Sans Malayalam embedded; runs split by script | See shaping note below |
| Print | **Deferred** - share/save PDF, print from viewer | Gap |
| Edit existing PDF, annotations, forms, OCR, redaction, encryption | **Phase 3** - not present, no fake controls | Gap, documented |
| Rich text (bold/italic/tables/images), templates, folders/favourites/trash, ARB localisation | **Phase 2** | Gap, documented |

## Malayalam shaping note (honest limit)

Flutter preview uses the platform text engine with bundled Noto
Malayalam fonts, so conjuncts/chillus shape correctly on screen.
PDF export uses the pure-Dart `pdf` package, which embeds the fonts
and writes real, extractable text, but has **no complex-script
shaping engine**: Malayalam glyphs are placed in logical order, so
some conjuncts/ligatures may render imperfectly in the PDF even
though copy/search returns the correct Unicode. Verifying and fixing
this (shaped-glyph PDF path) is a Phase 2 release gate; do not claim
perfect Malayalam PDF rendering until checked on device with the
fixtures in the master prompt.

## Toolchain (Phase 1 pins)

Flutter 3.50.3 / Dart 3.14.3, JDK 17, AGP 9.3.1, Gradle 9.5.0,
Kotlin 2.4.20, compileSdk/targetSdk 37, minSdk 24.
Only dependency: `pdf 3.13.1` (pure Dart). File picking/saving/sharing
are native SAF code, so no plugin AGP-compatibility risk.
