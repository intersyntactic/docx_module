/// The rule, in one sentence, by which the reader's text and
/// `PlainDocument.parse`'s Markdown escape a document's own characters. A
/// tool description that hands the reader's text to a model, or takes
/// Markdown for `writeDocx` from one, quotes it.
const backslashEscapingSentence =
    r'A backslash before an ASCII punctuation character, as in \# or \[, '
    r"marks that character as the document's own text rather than Markdown "
    r"or one of the reader's markers, so \\ is one backslash; any other "
    r"backslash is just a backslash, and escaping doesn't make **, __, a "
    r'backtick or [text](link) writable.';

/// What follows `[` to make each of the reader's markers.
enum MarkerWord {
  note('^'),
  comment('comment '),
  deleted('deleted '),
  inserted('inserted '),
  equation('equation '),
  image('image '),
  chart('chart '),
  alsoInDocument('Also in this document:');

  const MarkerWord(this.word);

  final String word;

  /// How the marker starts: `[` and its word.
  String get opening => '[$word';
}

/// One piece of a paragraph or of a marker's text.
sealed class TextPiece {
  const TextPiece(this.text);

  final String text;
}

/// The document's own words, which are escaped.
final class DocumentText extends TextPiece {
  const DocumentText(super.text);
}

/// One of the reader's markers, written as it is.
final class ReaderMarker extends TextPiece {
  const ReaderMarker._(super.text);

  /// The marker that [word] opens, with [rest] after the word: `[`, the
  /// word, then [rest], which the reader builds and ends with `]`.
  ReaderMarker(MarkerWord word, String rest) : this._('${word.opening}$rest');
}

/// Whether [unit] is an ASCII punctuation character, which a backslash
/// escapes.
bool isAsciiPunctuation(int unit) =>
    (unit >= 0x21 && unit <= 0x2F) ||
    (unit >= 0x3A && unit <= 0x40) ||
    (unit >= 0x5B && unit <= 0x60) ||
    (unit >= 0x7B && unit <= 0x7E);

/// Whether [unit] may end a line for a program reading the text: a line
/// feed, carriage return, vertical tab, form feed, the file, group and
/// record separators, next line, and the line and paragraph separators.
bool _endsLine(int unit) =>
    (unit >= 0x0A && unit <= 0x0D) ||
    (unit >= 0x1C && unit <= 0x1E) ||
    unit == 0x85 ||
    unit == 0x2028 ||
    unit == 0x2029;

/// Every character that can end a line, as [_endsLine] has them.
final lineEnds = RegExp('[\n\v\f\r\x1C-\x1E\x85  ]');

/// A character that shows nothing: a format character, anything Unicode
/// says may be ignored when shown (a combining grapheme joiner, a
/// variation selector, a Hangul filler, an invisible tag), or the blank
/// braille pattern.
final _invisible = RegExp(
  r'^[\p{Cf}\p{Default_Ignorable_Code_Point}\u2800]$',
  unicode: true,
);

/// How many code units of [text] at [at] make one character that a line
/// can start with and still look as if the next one starts it: anything
/// `String.trim` takes away, or one that is [_invisible]. Zero for any
/// other.
int _unseen(String text, int at) {
  final unit = text.codeUnitAt(at);
  if (String.fromCharCode(unit).trim().isEmpty) return 1;
  final pair =
      unit >= 0xD800 &&
      unit <= 0xDBFF &&
      at + 1 < text.length &&
      text.codeUnitAt(at + 1) >= 0xDC00 &&
      text.codeUnitAt(at + 1) <= 0xDFFF;
  final character = pair ? text.substring(at, at + 2) : text[at];
  return _invisible.hasMatch(character) ? character.length : 0;
}

/// Whether a [MarkerWord] follows the `[` at [at] in [text].
bool _startsMarker(String text, int at) =>
    MarkerWord.values.any((marker) => text.startsWith(marker.word, at + 1));

/// Each character that can open a Markdown block (a heading, list item,
/// table row or delimiter row, rule, setext underline, quote, HTML, code
/// fence or link reference definition) when it is first on a line. It is
/// escaped there whatever follows it, rather than only where some grammar
/// would take it as structure.
const _opensBlock = '#-*+|><=_~:`[';

/// An ordered list item's number; the `.` or `)` after it is escaped, since
/// a backslash before a digit escapes nothing.
final _numberAtLineStart = RegExp(r'[0-9]{1,9}(?=[.)])');

/// [text], one block's words, escaped so that `PlainDocument.parse` reads it
/// back as the same words and nothing in it reads as structure or a marker.
/// With [atLineStart] false, [text] starts mid-line.
String escapedBodyText(String text, {bool atLineStart = true}) => escapedPieces(
  [DocumentText(text)],
  inMarker: false,
  atLineStart: atLineStart,
);

/// [text] as it sits inside one of the reader's markers, which ends at its
/// first unescaped `]`.
String escapedMarkerText(String text) =>
    escapedPieces([DocumentText(text)], inMarker: true, atLineStart: false);

/// [pieces] joined, with the document's words escaped in one pass over the
/// whole, so a line's structure spelled across pieces, or either side of a
/// marker, is escaped all the same:
///
/// - every `[`, so that the only `[` left bare is the start of one of the
///   reader's own markers, however a forged one is spelled;
/// - a `\` before ASCII punctuation, a marker's own `[` included, as `\\`;
///   with [inMarker], every `\`, and every `]` as `\]`;
/// - the first character of a line, past any characters [_unseen] counts,
///   when it can open a Markdown block, with a `\` before it; or the `.` or
///   `)` after a number that starts a line. [atLineStart] says whether the
///   first piece starts a line.
String escapedPieces(
  List<TextPiece> pieces, {
  required bool inMarker,
  required bool atLineStart,
}) {
  final text = pieces.map((piece) => piece.text).join();
  final isMarker = [
    for (final piece in pieces)
      for (var i = 0; i < piece.text.length; i++) piece is ReaderMarker,
  ];
  final out = StringBuffer();
  var lineStart = atLineStart;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (isMarker[i]) {
      out.writeCharCode(unit);
      lineStart = false;
      continue;
    }
    if (_endsLine(unit)) {
      out.writeCharCode(unit);
      lineStart = true;
      continue;
    }
    if (lineStart) {
      if (_unseen(text, i) case final length when length > 0) {
        out.write(text.substring(i, i + length));
        i += length - 1;
        continue;
      }
      lineStart = false;
      if (_numberAtLineStart.matchAsPrefix(text, i) case final number?) {
        out
          ..write(number[0])
          ..write(r'\')
          ..write(text[number.end]);
        i = number.end;
        continue;
      }
      if (_opensBlock.contains(String.fromCharCode(unit))) {
        out
          ..write(r'\')
          ..writeCharCode(unit);
        continue;
      }
    }
    final next = i + 1 < text.length ? text.codeUnitAt(i + 1) : null;
    if (unit == _backslash &&
        (inMarker || (next != null && isAsciiPunctuation(next)))) {
      out.write(r'\\');
    } else if (inMarker && unit == _closeBracket) {
      out.write(r'\]');
    } else if (unit == _openBracket) {
      out.write(r'\[');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// [escaped] with each backslash before punctuation taken as escaping it,
/// or null when it holds an unescaped `[` before a [MarkerWord].
String? unescapedBodyText(String escaped) {
  final out = StringBuffer();
  for (var i = 0; i < escaped.length; i++) {
    final unit = escaped.codeUnitAt(i);
    if (unit == _backslash &&
        i + 1 < escaped.length &&
        isAsciiPunctuation(escaped.codeUnitAt(i + 1))) {
      out.writeCharCode(escaped.codeUnitAt(++i));
    } else if (unit == _openBracket && _startsMarker(escaped, i)) {
      return null;
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// [escaped], already escaped text, with each `|` that no backslash
/// escapes escaped, for a table cell.
String escapedBars(String escaped) {
  final out = StringBuffer();
  for (var i = 0; i < escaped.length; i++) {
    final unit = escaped.codeUnitAt(i);
    if (unit == _backslash &&
        i + 1 < escaped.length &&
        isAsciiPunctuation(escaped.codeUnitAt(i + 1))) {
      out
        ..writeCharCode(unit)
        ..writeCharCode(escaped.codeUnitAt(++i));
    } else if (unit == _bar) {
      out.write(r'\|');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// Whether a cut at [at] in [text], escaped text as characters, would part
/// an escape from what it escapes: punctuation at [at], after an odd
/// number of backslashes. A backslash before anything else is itself.
bool splitsEscape(List<int> text, int at) {
  if (at >= text.length || !isAsciiPunctuation(text[at])) return false;
  var backslashes = 0;
  while (at - backslashes > 0 && text[at - backslashes - 1] == _backslash) {
    backslashes++;
  }
  return backslashes.isOdd;
}

const _backslash = 0x5C;
const _openBracket = 0x5B;
const _closeBracket = 0x5D;
const _bar = 0x7C;
