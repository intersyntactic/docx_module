/// The rule, in one sentence, by which the reader's text and
/// `PlainDocument.parse`'s Markdown escape a document's own characters. A
/// tool description that hands the reader's text to a model, or takes
/// Markdown for `writeDocx` from one, quotes it.
const backslashEscapingSentence =
    r'A backslash before an ASCII punctuation character, as in \# or '
    r"\[comment, marks that character as the document's own text rather "
    r"than Markdown or one of the reader's markers, so \\ is one backslash; "
    r'any other backslash is just a backslash.';

/// What follows `[` to make one of the reader's markers.
const markerWords = [
  '^',
  'comment ',
  'deleted ',
  'inserted ',
  'equation ',
  'image ',
  'chart ',
  'Also in this document:',
];

/// One piece of a paragraph or of a marker's text: the document's own
/// words, which are escaped, or one of the reader's markers, written as it
/// is.
typedef TextPiece = ({String text, bool isMarker});

/// Whether [unit] is an ASCII punctuation character, which a backslash
/// escapes.
bool isAsciiPunctuation(int unit) =>
    (unit >= 0x21 && unit <= 0x2F) ||
    (unit >= 0x3A && unit <= 0x40) ||
    (unit >= 0x5B && unit <= 0x60) ||
    (unit >= 0x7B && unit <= 0x7E);

/// Whether [unit] ends a line, as a model reading Markdown takes it.
bool _endsLine(int unit) =>
    unit == 0x0A || unit == 0x0D || unit == 0x2028 || unit == 0x2029;

/// Whether `String.trim` takes [unit] away, so that what follows it may
/// end up first on a line.
bool _trimmed(int unit) => String.fromCharCode(unit).trim().isEmpty;

/// Whether a marker word follows the `[` at [at] in [text].
bool _startsMarker(String text, int at) =>
    markerWords.any((word) => text.startsWith(word, at + 1));

/// The start of a line that `PlainDocument.parse` or a model reading
/// Markdown takes as structure: a heading, a list item, a table row, a
/// rule, a quote, HTML or a code fence. Its first character is escaped.
final _structureAtLineStart = RegExp(
  r'#+(?=[ \t\r\n]|$)|[-*+](?=[ \t])|[|><]|```|~~~|'
  r'(?:=+|-{3,}|\*{3,}|_{3,})[ \t]*(?=[\r\n]|$)',
);

/// An ordered list item's number; the `.` or `)` after it is escaped, since
/// a backslash before a digit escapes nothing.
final _numberAtLineStart = RegExp(r'[0-9]{1,9}(?=[.)][ \t])');

/// [text], one block's words, escaped so that `PlainDocument.parse` reads it
/// back as the same words and nothing in it reads as structure or a marker.
/// With [atLineStart] false, [text] starts mid-line.
String escapedBodyText(String text, {bool atLineStart = true}) => escapedPieces(
  [(text: text, isMarker: false)],
  inMarker: false,
  atLineStart: atLineStart,
);

/// [text] as it sits inside one of the reader's markers, which ends at its
/// first unescaped `]`.
String escapedMarkerText(String text) => escapedPieces(
  [(text: text, isMarker: false)],
  inMarker: true,
  atLineStart: false,
);

/// [pieces] joined, with the document's words escaped in one pass over the
/// whole, so a marker word or a line's structure spelled across pieces, or
/// either side of a marker, is escaped all the same:
///
/// - a `\` before ASCII punctuation, a marker's own `[` included, as `\\`;
///   with [inMarker], every `\`, and every `]` as `\]`;
/// - a `[` before a [markerWords] entry as `\[`;
/// - the first character of a line that would read as structure, past any
///   characters `String.trim` takes away, with a `\` before it, or after
///   an ordered item's number. [atLineStart] says whether the first piece
///   starts a line.
String escapedPieces(
  List<TextPiece> pieces, {
  required bool inMarker,
  required bool atLineStart,
}) {
  final text = pieces.map((piece) => piece.text).join();
  final isMarker = [
    for (final piece in pieces)
      for (var i = 0; i < piece.text.length; i++) piece.isMarker,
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
      if (_trimmed(unit)) {
        out.writeCharCode(unit);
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
      if (_structureAtLineStart.matchAsPrefix(text, i) != null) {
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
    } else if (unit == _openBracket && _startsMarker(text, i)) {
      out.write(r'\[');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// [escaped] with each backslash before punctuation taken as escaping it,
/// or null when it holds an unescaped `[` before a [markerWords] entry.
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

/// Whether [text] has an odd number of backslashes just before [at], so
/// that a cut at [at] would part an escape from what it escapes.
bool splitsEscape(List<int> text, int at) {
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
