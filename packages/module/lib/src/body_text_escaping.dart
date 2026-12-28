/// The escaping rule in one sentence, for the descriptions of tools that
/// show the reader's text to a model or take Markdown from one.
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

/// Whether [unit] may end a line for whatever reads the text: LF to CR,
/// the file to record separators, NEL, and the line and paragraph separators.
bool _endsLine(int unit) =>
    (unit >= 0x0A && unit <= 0x0D) ||
    (unit >= 0x1C && unit <= 0x1E) ||
    unit == 0x85 ||
    unit == 0x2028 ||
    unit == 0x2029;

/// Every character that can end a line, as [_endsLine] has them.
final lineEnds = RegExp('[\n\v\f\r\x1C-\x1E\x85  ]');

/// [text] with each line end, and the white space around it, as one space.
String onOneLine(String text) => text.replaceAllMapped(
  _lineEndOrSpaces,
  (match) => match[0]!.contains(lineEnds) ? ' ' : match[0]!,
);

/// A line end with the white space around it, or else a whole run of white
/// space. Without the second, a long run with no line end is searched again
/// from each of its characters.
final _lineEndOrSpaces = RegExp('\\s*(?:${lineEnds.pattern})\\s*|\\s+');

/// A character that shows nothing: a format or default-ignorable
/// character, or the blank braille pattern.
final _invisible = RegExp(
  r'^[\p{Cf}\p{Default_Ignorable_Code_Point}\u2800]$',
  unicode: true,
);

/// How many code units at [at] make a character that `String.trim` takes
/// away or that is [_invisible]; zero for any other.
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

/// Each character that can open a Markdown block when it is first on a
/// line, escaped there whatever follows it.
const _opensBlock = '#-*+|><=_~:`[';

/// A character reference, which Markdown reads as the character it names,
/// such as `&#91;` for `[`.
final _characterReference = RegExp(
  r'&(?:#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[A-Za-z][A-Za-z0-9]{0,31});',
);

/// An ordered list item's number; the `.` or `)` after it is escaped, since
/// a backslash before a digit escapes nothing.
final _numberAtLineStart = RegExp(r'[0-9]{1,9}(?=[.)])');

/// [text], one block's words, escaped; with [atLineStart] false it starts
/// mid-line.
String escapedBodyText(String text, {bool atLineStart = true}) => escapedPieces(
  [DocumentText(text)],
  inMarker: false,
  atLineStart: atLineStart,
);

/// [text] as it sits inside one of the reader's markers, which ends at its
/// first unescaped `]`.
String escapedMarkerText(String text) =>
    escapedPieces([DocumentText(text)], inMarker: true, atLineStart: false);

/// [pieces] joined in one pass: the markers as they are, and the document's
/// words with every `[`, a `&` that starts a character reference, what
/// would join onto a marker, and what would open a line's block escaped.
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
    final afterMarker = i > 0 && isMarker[i - 1];
    final beforeMarker = i + 1 < text.length && isMarker[i + 1];
    if (unit == _backslash &&
        (inMarker ||
            (next != null && (isAsciiPunctuation(next) || _endsLine(next))))) {
      out.write(r'\\');
    } else if ((afterMarker && (unit == _colon || unit == _openParen)) ||
        (beforeMarker && unit == _bang)) {
      out
        ..write(r'\')
        ..writeCharCode(unit);
    } else if (inMarker && unit == _closeBracket) {
      out.write(r'\]');
    } else if (unit == _ampersand &&
        _characterReference.matchAsPrefix(text, i) != null) {
      out.write(r'\&');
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

const _bang = 0x21;
const _ampersand = 0x26;
const _openParen = 0x28;
const _colon = 0x3A;
const _backslash = 0x5C;
const _openBracket = 0x5B;
const _closeBracket = 0x5D;
const _bar = 0x7C;
