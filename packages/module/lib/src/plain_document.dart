import 'package:checked_json/checked_json.dart' show isInterchangeText;

import 'body_text_escaping.dart';

/// Why Markdown was refused as a document to write: by
/// [PlainDocument.parse], or, as [documentTooLarge], by
/// `buildDocxFromMarkdown` once parsed. A closed set, so the reason can go
/// back to the model that wrote the Markdown with no text of its own in it
/// beyond a line number.
enum MarkdownRefusalReason {
  /// More than [PlainDocument.maxMarkdownChars] characters.
  tooLarge,

  /// A document whose `.docx` would be more than `maxWrittenBytes`. Only
  /// `buildDocxFromMarkdown` gives this, never [PlainDocument.parse].
  documentTooLarge,

  /// No blocks at all.
  empty,

  /// Two blocks with no blank line between them. A paragraph is one line.
  blocksNotSeparated,

  /// A line that starts with a space where no list item is.
  leadingSpace,

  /// A setext underline (`===`) or a thematic break (`---`, `***`).
  ruleOrUnderline,

  /// A code fence or indented code.
  code,

  /// A list right after another list, which the reader shows as one list.
  /// Put a paragraph between them, or make them one list.
  listsNotSeparated,

  /// A `>` quote.
  quote,

  /// A line that starts with `<`, as HTML does.
  html,

  /// Bold, italic or code (`**`, `__`, a backtick), a link or an image,
  /// escaped or not.
  formatting,

  /// More than six `#`.
  headingTooDeep,

  /// A heading, list item or paragraph with no words.
  emptyText,

  /// A control character other than a tab, a line or paragraph separator
  /// or next line (a block is one line), a lone surrogate or a
  /// noncharacter.
  unwritableCharacter,

  /// Text the reader would show as one of its own markers, such as
  /// `[comment c1]` or `[^1]`. Escaped, as `\[comment c1]`, it is text.
  looksLikeMarker,

  /// A list item indented by other than two spaces a level, or more than
  /// one level deeper than the item before it.
  listIndent,

  /// More than [ItemList.maxDepth] levels of list.
  listTooDeep,

  /// Bulleted and numbered items at the same level of one list.
  listKindsMixed,

  /// A table with no `| --- |` row after its first.
  tableWithoutSeparator,

  /// A table row with a different number of cells from the first.
  tableRowWidth,

  /// A table of one column, which reads back as paragraphs.
  tableOneColumn,
}

/// Markdown refused as a [PlainDocument], at 1-based [line] (0 when it is
/// the whole text).
final class MarkdownRefused extends FormatException {
  MarkdownRefused(this.reason, this.line) : super('line $line: ${reason.name}');

  final MarkdownRefusalReason reason;
  final int line;
}

/// A document of headings, paragraphs, lists and tables, with no
/// formatting: what can be written to a `.docx` and read back as the same
/// text.
///
/// Its Markdown is the light Markdown the reader writes, and [render]
/// writes it back that way, so `WordDocument.read(writeDocx(d)).text ==
/// d.render()`.
final class PlainDocument {
  PlainDocument._(this.blocks);

  /// The most Markdown [parse] reads.
  static const maxMarkdownChars = 1 << 20;

  /// At least one.
  final List<PlainBlock> blocks;

  /// [markdown] as a document, or [MarkdownRefused] naming the first line
  /// that isn't one this reads. One pass, a line at a time, with no
  /// backtracking, since the text may have been steered by a stranger.
  ///
  /// A block is a heading line, a run of list item lines, a run of table
  /// lines or one paragraph line, and blocks are a blank line apart. Text
  /// is escaped as [backslashEscapingSentence] says, and `\|` is a `|` in a
  /// table cell.
  factory PlainDocument.parse(String markdown) {
    if (markdown.length > maxMarkdownChars) {
      throw MarkdownRefused(MarkdownRefusalReason.tooLarge, 0);
    }
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final blocks = <PlainBlock>[];
    var i = 0;
    var afterBlank = true;
    while (i < lines.length) {
      final line = lines[i];
      if (line.trim().isEmpty) {
        afterBlank = true;
        i++;
        continue;
      }
      if (!afterBlank) {
        throw MarkdownRefused(MarkdownRefusalReason.blocksNotSeparated, i + 1);
      }
      afterBlank = false;
      if (_listItem.hasMatch(line)) {
        if (blocks.lastOrNull is ItemList) {
          throw MarkdownRefused(MarkdownRefusalReason.listsNotSeparated, i + 1);
        }
        final end = _runEnd(lines, i, (l) => _listItem.hasMatch(l));
        blocks.add(ItemList._parse(lines, i, end));
        i = end;
      } else if (line.startsWith('|')) {
        final end = _runEnd(lines, i, (l) => l.startsWith('|'));
        blocks.add(Table._parse(lines, i, end));
        i = end;
      } else {
        blocks.add(_single(line, i + 1));
        i++;
      }
    }
    if (blocks.isEmpty) throw MarkdownRefused(MarkdownRefusalReason.empty, 0);
    return PlainDocument._(List.unmodifiable(blocks));
  }

  /// The document as the reader writes it: blocks a blank line apart.
  String render() => blocks.map((b) => b.render()).join('\n\n');

  static int _runEnd(List<String> lines, int from, bool Function(String) on) {
    var end = from;
    while (end < lines.length && on(lines[end])) {
      end++;
    }
    return end;
  }

  static PlainBlock _single(String line, int number) {
    if (line.startsWith(' ') || line.startsWith('\t')) {
      throw MarkdownRefused(
        line.startsWith('    ') || line.startsWith('\t')
            ? MarkdownRefusalReason.code
            : MarkdownRefusalReason.leadingSpace,
        number,
      );
    }
    if (_rule.hasMatch(line)) {
      throw MarkdownRefused(MarkdownRefusalReason.ruleOrUnderline, number);
    }
    if (line.startsWith('```') || line.startsWith('~~~')) {
      throw MarkdownRefused(MarkdownRefusalReason.code, number);
    }
    if (line.startsWith('>')) {
      throw MarkdownRefused(MarkdownRefusalReason.quote, number);
    }
    if (line.startsWith('<')) {
      throw MarkdownRefused(MarkdownRefusalReason.html, number);
    }
    if (_heading.firstMatch(line) case final match?) {
      final hashes = match[1]!.length;
      if (hashes > 6) {
        throw MarkdownRefused(MarkdownRefusalReason.headingTooDeep, number);
      }
      return Heading._(hashes, _text(match[2] ?? '', number));
    }
    return Paragraph._(_text(line, number));
  }

  /// [raw] trimmed, as the reader trims a paragraph, unescaped and checked.
  static String _text(String raw, int number) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw MarkdownRefused(MarkdownRefusalReason.emptyText, number);
    }
    final text = unescapedBodyText(trimmed);
    if (text == null) {
      throw MarkdownRefused(MarkdownRefusalReason.looksLikeMarker, number);
    }
    if (_unwritable.hasMatch(text) || !isInterchangeText(text)) {
      throw MarkdownRefused(MarkdownRefusalReason.unwritableCharacter, number);
    }
    if (_formatting.hasMatch(text)) {
      throw MarkdownRefused(MarkdownRefusalReason.formatting, number);
    }
    return text;
  }
}

final _listItem = RegExp(r'^( *)([-*+]|[0-9]{1,9}[.)]) (.*)$');
final _heading = RegExp(r'^(#+)(?: (.*)|$)');
final _rule = RegExp(r'^(=+|-{3,}|\*{3,}|_{3,})\s*$');
final _unwritable = RegExp('[\u0000-\u0008\u000A-\u001F\u0085\u2028\u2029]');

/// Bold, code, or a link or an image: a `[` whose `](` follows with no
/// bracket between, which matches the same lines as allowing a `[` between
/// and takes time linear in the line, not quadratic.
final _formatting = RegExp(r'\*\*|__|`|!?\[[^\[\]]*\]\(');
final _separatorCell = RegExp(r'^:?-+:?$');

/// One block of a [PlainDocument].
sealed class PlainBlock {
  const PlainBlock();

  /// The block as the reader writes it.
  String render();
}

/// A heading, [level] 1 to 6.
final class Heading extends PlainBlock {
  const Heading._(this.level, this.text);

  final int level;
  final String text;

  @override
  String render() => '${'#' * level} ${escapedBodyText(text)}';
}

/// A paragraph: one line of words.
final class Paragraph extends PlainBlock {
  const Paragraph._(this.text);

  final String text;

  @override
  String render() => escapedBodyText(text);
}

/// Whether a list numbers its items or bullets them.
enum ListKind { ordered, bulleted }

/// A list, numbered from 1 or bulleted, whose items may each hold a list
/// one level deeper.
final class ItemList extends PlainBlock {
  const ItemList._(this.kind, this.items);

  /// The most levels a list nests, as Word numbers them.
  static const maxDepth = 9;

  final ListKind kind;

  /// At least one.
  final List<ListItem> items;

  /// The kind of list at each depth, from 0, which one list keeps the same
  /// at every depth, since Word gives a list one numbering definition.
  List<ListKind> get kinds {
    final kinds = <ListKind>[kind];
    void walk(ItemList list, int depth) {
      for (final item in list.items) {
        if (item.nested case final nested?) {
          if (kinds.length == depth + 1) kinds.add(nested.kind);
          walk(nested, depth + 1);
        }
      }
    }

    walk(this, 0);
    return kinds;
  }

  @override
  String render() => _lines(0).join('\n');

  List<String> _lines(int depth) => [
    for (final (i, item) in items.indexed) ...[
      '${'  ' * depth}${kind == ListKind.ordered ? '${i + 1}.' : '-'} '
          '${escapedBodyText(item.text)}',
      ...?item.nested?._lines(depth + 1),
    ],
  ];

  /// The list in [lines] from [from] up to [end], every one a list item.
  static ItemList _parse(List<String> lines, int from, int end) {
    // Builders for the list open at each depth, outermost first.
    final open = <({ListKind kind, List<_ItemBuilder> items})>[];
    final kinds = <ListKind>[];
    for (var i = from; i < end; i++) {
      final number = i + 1;
      final match = _listItem.firstMatch(lines[i])!;
      final spaces = match[1]!.length;
      if (spaces.isOdd) {
        throw MarkdownRefused(MarkdownRefusalReason.listIndent, number);
      }
      final depth = spaces ~/ 2;
      if (depth > open.length || (open.isEmpty && depth > 0)) {
        throw MarkdownRefused(MarkdownRefusalReason.listIndent, number);
      }
      if (depth >= maxDepth) {
        throw MarkdownRefused(MarkdownRefusalReason.listTooDeep, number);
      }
      final marker = match[2]!;
      final kind = '-*+'.contains(marker)
          ? ListKind.bulleted
          : ListKind.ordered;
      if (depth < kinds.length && kinds[depth] != kind) {
        throw MarkdownRefused(MarkdownRefusalReason.listKindsMixed, number);
      }
      if (depth == kinds.length) kinds.add(kind);
      final text = PlainDocument._text(match[3]!, number);
      if (depth == open.length) {
        // One level deeper: a new list under the last item of the one above.
        final list = (kind: kind, items: <_ItemBuilder>[]);
        if (open.isNotEmpty) open.last.items.last.nested = list;
        open.add(list);
      } else {
        open.removeRange(depth + 1, open.length);
      }
      open[depth].items.add(_ItemBuilder(text));
    }
    return _build(open.first);
  }

  static ItemList _build(({ListKind kind, List<_ItemBuilder> items}) list) =>
      ItemList._(
        list.kind,
        List.unmodifiable([
          for (final item in list.items)
            ListItem._(item.text, switch (item.nested) {
              final nested? => _build(nested),
              null => null,
            }),
        ]),
      );
}

final class _ItemBuilder {
  _ItemBuilder(this.text);

  final String text;
  ({ListKind kind, List<_ItemBuilder> items})? nested;
}

/// One item of an [ItemList]: its words, and the list under it, if any.
final class ListItem {
  const ListItem._(this.text, this.nested);

  final String text;
  final ItemList? nested;
}

/// A table of at least two columns, its first row the header, every row
/// as wide as the first.
final class Table extends PlainBlock {
  const Table._(this.rows);

  /// At least one, each of at least two cells. A cell may be empty.
  final List<List<String>> rows;

  int get width => rows.first.length;

  @override
  String render() {
    String line(Iterable<String> cells) =>
        '| ${cells.map((c) => escapedBars(escapedBodyText(c))).join(' | ')} |';
    return [
      line(rows.first),
      '| ${List.filled(width, '---').join(' | ')} |',
      for (final row in rows.skip(1)) line(row),
    ].join('\n');
  }

  static Table _parse(List<String> lines, int from, int end) {
    final rows = <List<String>>[];
    for (var i = from; i < end; i++) {
      final number = i + 1;
      final cells = _cells(lines[i], number);
      if (i == from + 1) {
        if (!cells.every(_separatorCell.hasMatch)) {
          throw MarkdownRefused(
            MarkdownRefusalReason.tableWithoutSeparator,
            number,
          );
        }
        if (cells.length != rows.first.length) {
          throw MarkdownRefused(MarkdownRefusalReason.tableRowWidth, number);
        }
        continue;
      }
      if (rows.isNotEmpty && cells.length != rows.first.length) {
        throw MarkdownRefused(MarkdownRefusalReason.tableRowWidth, number);
      }
      rows.add([
        for (final cell in cells)
          cell.isEmpty ? '' : PlainDocument._text(cell, number),
      ]);
    }
    if (end - from < 2) {
      throw MarkdownRefused(
        MarkdownRefusalReason.tableWithoutSeparator,
        from + 1,
      );
    }
    if (rows.first.length < 2) {
      throw MarkdownRefused(MarkdownRefusalReason.tableOneColumn, from + 1);
    }
    return Table._(List.unmodifiable(rows.map(List<String>.unmodifiable)));
  }

  /// The cells of a `| a | b |` row, each trimmed and still escaped: a `|`
  /// that no backslash escapes parts two cells.
  static List<String> _cells(String line, int number) {
    final trimmed = line.trimRight();
    final cells = <String>[];
    final cell = StringBuffer();
    for (var i = 1; i < trimmed.length; i++) {
      final unit = trimmed.codeUnitAt(i);
      if (unit == _backslash &&
          i + 1 < trimmed.length &&
          isAsciiPunctuation(trimmed.codeUnitAt(i + 1))) {
        cell
          ..writeCharCode(unit)
          ..writeCharCode(trimmed.codeUnitAt(++i));
      } else if (unit == _bar) {
        cells.add(cell.toString().trim());
        cell.clear();
      } else {
        cell.writeCharCode(unit);
      }
    }
    // A row ends at a `|`, so nothing is left after the last one.
    if (cells.isEmpty || cell.isNotEmpty) {
      throw MarkdownRefused(MarkdownRefusalReason.tableRowWidth, number);
    }
    return cells;
  }
}

const _backslash = 0x5C;
const _bar = 0x7C;
