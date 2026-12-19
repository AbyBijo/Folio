/// Pure writing-engine logic for Folio 1.4.0: find & replace family,
/// selection formatting, line formatting, chapters, outline and
/// chunk (paragraph block) operations. No Flutter imports, so every
/// operation is unit-testable and the UI stays a thin shell.

enum FindOp { replace, remove, addBefore, addAfter }

class TextMatch {
  final int start;
  final int end;
  const TextMatch(this.start, this.end);
}

bool _isWordChar(String ch) =>
    RegExp(r'[\p{L}\p{N}_]', unicode: true).hasMatch(ch);

/// All non-overlapping matches of [query] in [text].
List<TextMatch> findMatches(
  String text,
  String query, {
  bool caseSensitive = false,
  bool wholeWord = false,
}) {
  if (query.isEmpty || text.isEmpty) return const [];
  final haystack = caseSensitive ? text : text.toLowerCase();
  final needle = caseSensitive ? query : query.toLowerCase();
  final out = <TextMatch>[];
  var from = 0;
  while (from <= haystack.length - needle.length) {
    final at = haystack.indexOf(needle, from);
    if (at < 0) break;
    final end = at + needle.length;
    if (wholeWord) {
      final beforeOk = at == 0 || !_isWordChar(text[at - 1]);
      final afterOk = end >= text.length || !_isWordChar(text[end]);
      if (!beforeOk || !afterOk) {
        from = at + 1;
        continue;
      }
    }
    out.add(TextMatch(at, end));
    from = end;
  }
  return out;
}

/// Apply a find operation. [only] applies to a single match index;
/// [skip] excludes match indexes (the "all except" mode).
/// Returns the new text plus applied/skipped counts.
({String text, int applied, int skipped}) applyFindOp(
  String text,
  List<TextMatch> matches,
  FindOp op,
  String value, {
  Set<int> skip = const {},
  int? only,
}) {
  final buffer = StringBuffer();
  var cursor = 0;
  var applied = 0;
  var skipped = 0;
  for (var i = 0; i < matches.length; i++) {
    final match = matches[i];
    final excluded = skip.contains(i) || (only != null && only != i);
    buffer.write(text.substring(cursor, match.start));
    if (excluded) {
      buffer.write(text.substring(match.start, match.end));
      if (skip.contains(i)) skipped++;
    } else {
      applied++;
      switch (op) {
        case FindOp.replace:
          buffer.write(value);
        case FindOp.remove:
          break;
        case FindOp.addBefore:
          buffer.write(value);
          buffer.write(text.substring(match.start, match.end));
        case FindOp.addAfter:
          buffer.write(text.substring(match.start, match.end));
          buffer.write(value);
      }
    }
    cursor = match.end;
  }
  buffer.write(text.substring(cursor));
  return (text: buffer.toString(), applied: applied, skipped: skipped);
}

/// Wrap the selection in [left]/[right] markers, or unwrap when it
/// is already wrapped (inside the selection or directly around it).
/// With no selection, inserts [placeholder] wrapped and selected.
/// Returns new text and the selection to restore.
({String text, int start, int end}) wrapSelection(
  String text,
  int start,
  int end,
  String left,
  String right, {
  String placeholder = 'text',
}) {
  final s = start.clamp(0, text.length);
  final e = end.clamp(s, text.length);
  final selected = text.substring(s, e);
  // Already wrapped inside the selection: unwrap.
  if (selected.length >= left.length + right.length &&
      selected.startsWith(left) &&
      selected.endsWith(right)) {
    final inner =
        selected.substring(left.length, selected.length - right.length);
    return (
      text: text.replaceRange(s, e, inner),
      start: s,
      end: s + inner.length,
    );
  }
  // Markers directly around the selection: unwrap those.
  if (s >= left.length &&
      e + right.length <= text.length &&
      text.substring(s - left.length, s) == left &&
      text.substring(e, e + right.length) == right) {
    return (
      text: text.replaceRange(s - left.length, e + right.length, selected),
      start: s - left.length,
      end: s - left.length + selected.length,
    );
  }
  final inner = selected.isEmpty ? placeholder : selected;
  final replacement = '$left$inner$right';
  return (
    text: text.replaceRange(s, e, replacement),
    start: s + left.length,
    end: s + left.length + inner.length,
  );
}

/// Toggle a line prefix (heading, quote, list, alignment) on the
/// line containing [offset]. [alternatives] are mutually exclusive
/// prefixes replaced by [prefix] (e.g. `# ` / `## ` / `### `).
({String text, int offset}) toggleLinePrefix(
  String text,
  int offset,
  String prefix, {
  List<String> alternatives = const [],
}) {
  final at = offset.clamp(0, text.length);
  final lineStart = at == 0 ? 0 : text.lastIndexOf('\n', at - 1) + 1;
  final lineEndRaw = text.indexOf('\n', lineStart);
  final lineEnd = lineEndRaw < 0 ? text.length : lineEndRaw;
  final line = text.substring(lineStart, lineEnd);
  // Numbered list: any existing number toggles off.
  if (prefix == '1. ') {
    final existing = RegExp(r'^\d+[.)]\s+').firstMatch(line);
    if (existing != null) {
      return (
        text: text.replaceRange(lineStart, lineStart + existing.end, ''),
        offset: (at - existing.end).clamp(lineStart, text.length),
      );
    }
  }
  if (line.startsWith(prefix)) {
    return (
      text: text.replaceRange(lineStart, lineStart + prefix.length, ''),
      offset: (at - prefix.length).clamp(lineStart, text.length),
    );
  }
  for (final alt in alternatives) {
    if (alt != prefix && line.startsWith(alt)) {
      return (
        text: text.replaceRange(lineStart, lineStart + alt.length, prefix),
        offset: at + prefix.length - alt.length,
      );
    }
  }
  return (
    text: text.replaceRange(lineStart, lineStart, prefix),
    offset: at + prefix.length,
  );
}

// ---- Outline & chapters -------------------------------------------------

class OutlineEntry {
  final String title;
  final int level; // 1..3 headings, 0 = chapter break
  final int offset;
  const OutlineEntry(this.title, this.level, this.offset);
}

class _Line {
  final String text;
  final int start;
  final int end; // excluding newline
  const _Line(this.text, this.start, this.end);
}

List<_Line> _lines(String body) {
  final out = <_Line>[];
  var start = 0;
  while (start <= body.length) {
    final nl = body.indexOf('\n', start);
    if (nl < 0) {
      out.add(_Line(body.substring(start), start, body.length));
      break;
    }
    out.add(_Line(body.substring(start, nl), start, nl));
    start = nl + 1;
  }
  return out;
}

String _stripAlign(String line) =>
    line.replaceFirst(RegExp(r'^@(left|center|right)\s+'), '');

/// Headings and chapter breaks, in document order.
List<OutlineEntry> outlineEntries(String body) {
  final lines = _lines(body);
  final out = <OutlineEntry>[];
  for (var i = 0; i < lines.length; i++) {
    final line = _stripAlign(lines[i].text.trimRight());
    if (line.trim() == '***') {
      // Title from the next heading, when there is one.
      var title = '';
      for (var j = i + 1; j < lines.length && j <= i + 3; j++) {
        final next = _stripAlign(lines[j].text.trimRight());
        if (next.startsWith('# ')) {
          title = next.substring(2).trim();
          break;
        }
        if (next.trim().isNotEmpty) break;
      }
      out.add(OutlineEntry(title, 0, lines[i].start));
    } else if (line.startsWith('### ')) {
      out.add(OutlineEntry(line.substring(4).trim(), 3, lines[i].start));
    } else if (line.startsWith('## ')) {
      out.add(OutlineEntry(line.substring(3).trim(), 2, lines[i].start));
    } else if (line.startsWith('# ')) {
      out.add(OutlineEntry(line.substring(2).trim(), 1, lines[i].start));
    }
  }
  return out;
}

class Chapter {
  final String title;
  final int start; // segment start (includes break lines before heading)
  final int end; // segment end (start of next chapter)
  final int headingStart; // -1 for preamble without a heading
  final bool newPageBefore;
  const Chapter(this.title, this.start, this.end, this.headingStart,
      this.newPageBefore);
}

/// Chapters split at level-1 headings. A non-empty preamble before
/// the first heading is its own chapter with an empty title.
List<Chapter> chaptersOf(String body) {
  final lines = _lines(body);
  final headingIndexes = <int>[
    for (var i = 0; i < lines.length; i++)
      if (_stripAlign(lines[i].text.trimRight()).startsWith('# ')) i,
  ];
  if (headingIndexes.isEmpty) {
    return body.trim().isEmpty
        ? const []
        : [Chapter('', 0, body.length, -1, false)];
  }
  final out = <Chapter>[];
  final firstHeading = headingIndexes.first;
  // Break/blank lines directly before a heading belong to that
  // chapter's segment, so reordering carries its page break along.
  int segmentStart(int headingIndex) {
    var i = headingIndex;
    while (i > 0) {
      final prev = lines[i - 1].text.trim();
      if (prev.isEmpty || prev == '---' || prev == '***' || prev == '===') {
        i--;
      } else {
        break;
      }
    }
    return lines[i].start;
  }

  final firstStart = segmentStart(firstHeading);
  if (body.substring(0, firstStart).trim().isNotEmpty) {
    out.add(Chapter('', 0, firstStart, -1, false));
  }
  for (var c = 0; c < headingIndexes.length; c++) {
    final h = headingIndexes[c];
    final start = segmentStart(h);
    final end = c + 1 < headingIndexes.length
        ? segmentStart(headingIndexes[c + 1])
        : body.length;
    final before = body.substring(start, lines[h].start);
    out.add(Chapter(
      _stripAlign(lines[h].text.trimRight()).substring(2).trim(),
      start,
      end,
      lines[h].start,
      before.contains('---') || before.contains('***'),
    ));
  }
  return out;
}

/// Rename a chapter's heading (or add one to a preamble chapter).
String renameChapter(String body, Chapter chapter, String newTitle) {
  final title = newTitle.trim();
  if (title.isEmpty) return body;
  if (chapter.headingStart < 0) {
    return '# $title\n\n${body.substring(chapter.start)}';
  }
  final lineEndRaw = body.indexOf('\n', chapter.headingStart);
  final lineEnd = lineEndRaw < 0 ? body.length : lineEndRaw;
  final line = body.substring(chapter.headingStart, lineEnd);
  final align = RegExp(r'^@(left|center|right)\s+').firstMatch(line);
  final prefix = '${align?.group(0) ?? ''}# ';
  return body.replaceRange(chapter.headingStart, lineEnd, '$prefix$title');
}

/// Move a chapter one place up/down. Returns the body unchanged at
/// the edges.
String moveChapter(String body, int index, int direction) {
  final chapters = chaptersOf(body);
  final target = index + direction;
  if (index < 0 || index >= chapters.length) return body;
  if (target < 0 || target >= chapters.length) return body;
  final a = chapters[index < target ? index : target];
  final b = chapters[index < target ? target : index];
  final segA = body.substring(a.start, a.end).trimRight();
  final segB = body.substring(b.start, b.end).trimRight();
  final swapped = '$segB\n\n$segA\n';
  return body.replaceRange(a.start, b.end, swapped);
}

/// Ensure (or remove) a page break directly before a chapter.
String setChapterNewPage(String body, Chapter chapter, bool enabled) {
  if (chapter.headingStart <= 0) return body;
  final before = body.substring(chapter.start, chapter.headingStart);
  final hasBreak = before.contains('---') || before.contains('***');
  if (enabled && !hasBreak) {
    return body.replaceRange(
        chapter.headingStart, chapter.headingStart, '---\n');
  }
  if (!enabled && hasBreak) {
    final cleaned = before
        .split('\n')
        .where((l) => l.trim() != '---' && l.trim() != '***')
        .join('\n');
    return body.replaceRange(chapter.start, chapter.headingStart, cleaned);
  }
  return body;
}

// ---- Chunks (blank-line separated blocks) -------------------------------

class ChunkRange {
  final int start;
  final int end;
  const ChunkRange(this.start, this.end);
}

List<ChunkRange> _chunks(String text) {
  final out = <ChunkRange>[];
  var i = 0;
  while (i < text.length) {
    // Skip blank separators.
    while (i < text.length &&
        (text[i] == '\n' || text[i] == ' ' || text[i] == '\t')) {
      // A single space inside a line is not a separator; only skip
      // whitespace that is part of blank lines.
      if (text[i] != '\n') {
        final lineEnd = text.indexOf('\n', i);
        final rest =
            text.substring(i, lineEnd < 0 ? text.length : lineEnd);
        if (rest.trim().isNotEmpty) break;
        i = lineEnd < 0 ? text.length : lineEnd;
      } else {
        i++;
      }
    }
    if (i >= text.length) break;
    final start = i;
    var end = text.length;
    var scan = i;
    while (scan < text.length) {
      final nl = text.indexOf('\n', scan);
      if (nl < 0) {
        end = text.length;
        break;
      }
      final nextNl = text.indexOf('\n', nl + 1);
      final nextLine =
          text.substring(nl + 1, nextNl < 0 ? text.length : nextNl);
      if (nextLine.trim().isEmpty) {
        end = nl;
        break;
      }
      scan = nl + 1;
      end = text.length;
    }
    out.add(ChunkRange(start, end));
    i = end;
  }
  return out;
}

int _chunkIndexAt(List<ChunkRange> chunks, int offset) {
  for (var i = 0; i < chunks.length; i++) {
    if (offset <= chunks[i].end) return i;
  }
  return chunks.length - 1;
}

String _joinChunks(List<String> parts) =>
    parts.where((p) => p.trim().isNotEmpty).join('\n\n');

/// Move the chunk containing [offset] up/down.
({String text, int offset}) moveChunk(String text, int offset, int direction) {
  final chunks = _chunks(text);
  if (chunks.isEmpty) return (text: text, offset: offset);
  final index = _chunkIndexAt(chunks, offset);
  final target = index + direction;
  if (target < 0 || target >= chunks.length) {
    return (text: text, offset: offset);
  }
  final parts = [
    for (final c in chunks) text.substring(c.start, c.end).trimRight(),
  ];
  final moved = parts.removeAt(index);
  parts.insert(target, moved);
  final joined = _joinChunks(parts);
  var newOffset = 0;
  for (var i = 0; i < target; i++) {
    newOffset += parts[i].length + 2;
  }
  return (text: joined, offset: newOffset);
}

({String text, int offset}) duplicateChunk(String text, int offset) {
  final chunks = _chunks(text);
  if (chunks.isEmpty) return (text: text, offset: offset);
  final index = _chunkIndexAt(chunks, offset);
  final parts = [
    for (final c in chunks) text.substring(c.start, c.end).trimRight(),
  ];
  parts.insert(index + 1, parts[index]);
  var newOffset = 0;
  for (var i = 0; i <= index; i++) {
    newOffset += parts[i].length + 2;
  }
  return (text: _joinChunks(parts), offset: newOffset);
}

({String text, int offset}) deleteChunk(String text, int offset) {
  final chunks = _chunks(text);
  if (chunks.isEmpty) return (text: text, offset: offset);
  final index = _chunkIndexAt(chunks, offset);
  final parts = [
    for (final c in chunks) text.substring(c.start, c.end).trimRight(),
  ]..removeAt(index);
  final joined = _joinChunks(parts);
  return (text: joined, offset: chunks[index].start.clamp(0, joined.length));
}

/// Split the chunk at [offset] into two chunks.
({String text, int offset}) splitChunk(String text, int offset) {
  final at = offset.clamp(0, text.length);
  final before = text.substring(0, at).trimRight();
  final after = text.substring(at).trimLeft();
  if (before.isEmpty || after.isEmpty) return (text: text, offset: at);
  final joined = '$before\n\n$after';
  return (text: joined, offset: before.length + 2);
}

/// Merge the chunk containing [offset] with the next chunk.
({String text, int offset}) mergeChunkWithNext(String text, int offset) {
  final chunks = _chunks(text);
  if (chunks.length < 2) return (text: text, offset: offset);
  final index = _chunkIndexAt(chunks, offset);
  if (index >= chunks.length - 1) return (text: text, offset: offset);
  final parts = [
    for (final c in chunks) text.substring(c.start, c.end).trimRight(),
  ];
  parts[index] = '${parts[index]}\n${parts[index + 1]}';
  parts.removeAt(index + 1);
  return (text: _joinChunks(parts), offset: chunks[index].start);
}
