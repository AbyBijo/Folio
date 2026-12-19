import 'package:flutter/material.dart';

import 'glass.dart';
import 'settings.dart';
import 'ui_strings.dart';
import 'writing.dart';

/// Editor controller that highlights find matches in place:
/// every match softly, the current match strongly.
class HighlightController extends TextEditingController {
  List<TextMatch> matches = const [];
  int currentMatch = -1;

  HighlightController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (matches.isEmpty) {
      return TextSpan(text: text, style: style);
    }
    final accent = FolioPrefs.current.accentColor;
    final children = <TextSpan>[];
    var cursor = 0;
    for (var i = 0; i < matches.length; i++) {
      final match = matches[i];
      if (match.start > cursor) {
        children.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final start = match.start.clamp(0, text.length);
      final end = match.end.clamp(start, text.length);
      children.add(TextSpan(
        text: text.substring(start, end),
        style: TextStyle(
          backgroundColor: i == currentMatch
              ? accent.withValues(alpha: 0.55)
              : accent.withValues(alpha: 0.22),
        ),
      ));
      cursor = end;
    }
    if (cursor < text.length) {
      children.add(TextSpan(text: text.substring(cursor)));
    }
    return TextSpan(style: style, children: children);
  }
}

typedef ApplyText = void Function(String text, {int? selection});

/// Find & replace sheet: Replace / Remove / Add before / Add after,
/// each as One, All, or All except the matches the user skips.
Future<void> showFindReplaceSheet(
  BuildContext context, {
  required FolioStrings strings,
  required String Function() getText,
  required ApplyText onApply,
  required void Function(List<TextMatch> matches, int current) onHighlight,
  required void Function(int start, int end) onJump,
}) {
  final findController = TextEditingController();
  final valueController = TextEditingController();
  var op = FindOp.replace;
  var caseSensitive = false;
  var wholeWord = false;
  var matches = <TextMatch>[];
  var current = -1;
  final skip = <int>{};

  void recompute(void Function(void Function()) update) {
    matches = findMatches(getText(), findController.text,
        caseSensitive: caseSensitive, wholeWord: wholeWord);
    skip.removeWhere((i) => i >= matches.length);
    if (matches.isEmpty) {
      current = -1;
    } else if (current < 0 || current >= matches.length) {
      current = 0;
    }
    onHighlight(matches, current);
    update(() {});
  }

  void jumpTo(int index, void Function(void Function()) update) {
    if (matches.isEmpty) return;
    current = (index % matches.length + matches.length) % matches.length;
    onHighlight(matches, current);
    onJump(matches[current].start, matches[current].end);
    update(() {});
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Theme.of(context).brightness == Brightness.dark
        ? Colors.black.withValues(alpha: 0.50)
        : Colors.black.withValues(alpha: 0.16),
    sheetAnimationStyle: folioSheetAnimation,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) {
        void update(void Function() fn) => setSheet(fn);
        final accent = FolioPrefs.current.accentColor;
        Widget opChip(FindOp value, String label) => ChoiceChip(
              label: Text(label),
              selected: op == value,
              onSelected: (_) => update(() => op = value),
            );
        void apply({int? only, bool except = false}) {
          if (matches.isEmpty) return;
          final result = applyFindOp(
            getText(),
            matches,
            op,
            valueController.text,
            skip: except ? skip : const {},
            only: only,
          );
          onApply(result.text);
          skip.clear();
          showSuccessSnack(
              context, strings.doneSkipped(result.applied, result.skipped));
          recompute(update);
        }

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (context, controller) => GlassSheet(
            heading: strings.findReplace,
            controller: controller,
            children: [
              TextField(
                controller: findController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: strings.find,
                  prefixIcon: const Icon(Icons.search),
                  suffixText: matches.isEmpty
                      ? (findController.text.isEmpty
                          ? null
                          : strings.noMatches)
                      : strings.matchOf(current + 1, matches.length),
                ),
                onChanged: (_) => recompute(update),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                opChip(FindOp.replace, strings.replace),
                opChip(FindOp.remove, strings.remove),
                opChip(FindOp.addBefore, strings.addBefore),
                opChip(FindOp.addAfter, strings.addAfter),
              ]),
              if (op != FindOp.remove) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: valueController,
                  decoration: InputDecoration(
                    labelText: op == FindOp.replace
                        ? strings.replaceWith
                        : strings.addText,
                  ),
                ),
              ],
              Row(children: [
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(strings.matchCase),
                    value: caseSensitive,
                    onChanged: (v) {
                      caseSensitive = v ?? false;
                      recompute(update);
                    },
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(strings.wholeWord),
                    value: wholeWord,
                    onChanged: (v) {
                      wholeWord = v ?? false;
                      recompute(update);
                    },
                  ),
                ),
              ]),
              Row(children: [
                IconButton(
                  tooltip: strings.previous,
                  onPressed: matches.isEmpty
                      ? null
                      : () => jumpTo(current - 1, update),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: strings.next,
                  onPressed: matches.isEmpty
                      ? null
                      : () => jumpTo(current + 1, update),
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
                const Spacer(),
                Text(matches.isEmpty
                    ? strings.noMatches
                    : strings.matchesCount(matches.length)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: matches.isEmpty || current < 0
                        ? null
                        : () => apply(only: current),
                    child: Text(strings.one),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    onPressed: matches.isEmpty ? null : () => apply(),
                    child: Text(strings.all),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: matches.isEmpty || skip.isEmpty
                        ? null
                        : () => apply(except: true),
                    child: Text(strings.allExcept),
                  ),
                ),
              ]),
              if (matches.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(strings.skipThis,
                    style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.1,
                        color: Color(0xFF636366),
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (var i = 0; i < matches.length && i < 60; i++)
                  _matchRow(context, strings, getText(), matches[i], i,
                      current, skip.contains(i), (checked) {
                    update(() {
                      if (checked) {
                        skip.add(i);
                      } else {
                        skip.remove(i);
                      }
                    });
                  }, () => jumpTo(i, update)),
                if (matches.length > 60)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(strings.matchesCount(matches.length)),
                  ),
              ],
            ],
          ),
        );
      },
    ),
  ).whenComplete(() {
    onHighlight(const [], -1);
    findController.dispose();
    valueController.dispose();
  });
}

Widget _matchRow(
  BuildContext context,
  FolioStrings strings,
  String text,
  TextMatch match,
  int index,
  int current,
  bool skipped,
  ValueChanged<bool> onSkip,
  VoidCallback onTap,
) {
  final start = (match.start - 18).clamp(0, text.length);
  final end = (match.end + 18).clamp(0, text.length);
  final snippet =
      text.substring(start, end).replaceAll('\n', ' ').trim();
  return ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Checkbox(
      value: skipped,
      onChanged: (v) => onSkip(v ?? false),
    ),
    title: Text(
      snippet,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: index == current ? FontWeight.w700 : FontWeight.w400,
        decoration: skipped ? TextDecoration.lineThrough : null,
        color: skipped ? const Color(0xFF636366) : null,
      ),
    ),
    trailing: Text('${index + 1}'),
    onTap: onTap,
  );
}

/// Chapters + outline sheet. Chapters can be renamed, reordered and
/// set to start on a new page; outline entries jump to the heading.
Future<void> showChaptersSheet(
  BuildContext context, {
  required FolioStrings strings,
  required String Function() getText,
  required ApplyText onApply,
  required void Function(int offset) onJump,
  required bool startOnOutline,
}) {
  var tab = startOnOutline ? 1 : 0;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Theme.of(context).brightness == Brightness.dark
        ? Colors.black.withValues(alpha: 0.50)
        : Colors.black.withValues(alpha: 0.16),
    sheetAnimationStyle: folioSheetAnimation,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) {
        final body = getText();
        final chapters = chaptersOf(body);
        final outline = outlineEntries(body);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (context, controller) => GlassSheet(
            heading: tab == 0 ? strings.chapters : strings.outline,
            controller: controller,
            children: [
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text(strings.chapters)),
                  ButtonSegment(value: 1, label: Text(strings.outline)),
                ],
                selected: {tab},
                onSelectionChanged: (v) => setSheet(() => tab = v.first),
              ),
              const SizedBox(height: 12),
              if (tab == 0) ...[
                if (chapters.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(strings.chaptersEmpty,
                        textAlign: TextAlign.center),
                  ),
                for (var i = 0; i < chapters.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor:
                          FolioPrefs.current.accentColor.withValues(alpha: 0.14),
                      foregroundColor: FolioPrefs.current.accentColor,
                      child: Text('${i + 1}',
                          style:
                              const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    title: Text(
                      chapters[i].title.isEmpty
                          ? strings.untitledChapter
                          : chapters[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Row(children: [
                      Flexible(
                        child: Text(strings.chapterNewPage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      Switch(
                        value: chapters[i].newPageBefore,
                        onChanged: i == 0 && chapters[i].headingStart <= 0
                            ? null
                            : (v) {
                                onApply(setChapterNewPage(
                                    getText(), chaptersOf(getText())[i], v));
                                setSheet(() {});
                              },
                      ),
                    ]),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: strings.moveUp,
                        onPressed: i == 0
                            ? null
                            : () {
                                onApply(moveChapter(getText(), i, -1));
                                setSheet(() {});
                              },
                        icon: const Icon(Icons.arrow_upward, size: 19),
                      ),
                      IconButton(
                        tooltip: strings.moveDown,
                        onPressed: i >= chapters.length - 1
                            ? null
                            : () {
                                onApply(moveChapter(getText(), i, 1));
                                setSheet(() {});
                              },
                        icon: const Icon(Icons.arrow_downward, size: 19),
                      ),
                      IconButton(
                        tooltip: strings.renameChapter,
                        onPressed: () async {
                          final controller = TextEditingController(
                              text: chapters[i].title);
                          final name = await showDialog<String>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(strings.renameChapter),
                              content: TextField(
                                controller: controller,
                                autofocus: true,
                                decoration: InputDecoration(
                                    hintText: strings.chapterTitle),
                              ),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context),
                                    child: Text(strings.cancel)),
                                FilledButton(
                                    onPressed: () => Navigator.pop(
                                        context, controller.text),
                                    child: Text(strings.save)),
                              ],
                            ),
                          );
                          if (name != null && name.trim().isNotEmpty) {
                            onApply(renameChapter(
                                getText(), chaptersOf(getText())[i], name));
                            setSheet(() {});
                          }
                        },
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                    ]),
                    onTap: () {
                      Navigator.of(context).pop();
                      onJump(chapters[i].headingStart < 0
                          ? chapters[i].start
                          : chapters[i].headingStart);
                    },
                  ),
              ] else ...[
                if (outline.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(strings.outlineEmpty,
                        textAlign: TextAlign.center),
                  ),
                for (final entry in outline)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.only(
                        left: entry.level == 0
                            ? 0
                            : (entry.level - 1) * 22.0),
                    leading: Icon(
                      entry.level == 0
                          ? Icons.auto_stories_outlined
                          : Icons.notes_outlined,
                      size: 19,
                      color: entry.level <= 1
                          ? FolioPrefs.current.accentColor
                          : null,
                    ),
                    title: Text(
                      entry.title.isEmpty
                          ? strings.chapter
                          : entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: entry.level <= 1
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      onJump(entry.offset);
                    },
                  ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
