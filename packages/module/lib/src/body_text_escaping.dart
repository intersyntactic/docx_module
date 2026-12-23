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

/// Whether [unit] is an ASCII punctuation character, which a backslash
/// escapes.
bool isAsciiPunctuation(int unit) =>
    (unit >= 0x21 && unit <= 0x2F) ||
    (unit >= 0x3A && unit <= 0x40) ||
    (unit >= 0x5B && unit <= 0x60) ||
    (unit >= 0x7B && unit <= 0x7E);

/// Whether a marker word follows the `[` at [at] in [text].
bool _startsMarker(String text, int at) =>
    markerWords.any((word) => text.startsWith(word, at + 1));

/// The start of a line that `PlainDocument.parse` reads as structure: a
/// heading, a list item, a table row, a rule, a quote, HTML or a code fence.
/// Its first character is escaped.
final _structureAtLineStart = RegExp(
  r'#+(?=[ \n]|$)|[-*+](?= )|[|><]|```|~~~|(?:=+|-{3,}|\*{3,}|_{3,})[ \t]*(?=\n|$)',
);

/// An ordered list item's number; the `.` or `)` after it is escaped, since
/// a backslash before a digit escapes nothing.
final _numberAtLineStart = RegExp(r'[0-9]{1,9}(?=[.)] )');

/// When a line of [text] starting at [i] would read as structure, writes
/// it to [out] up to and including its escaped character, and returns that
/// character's index.
int? _escapedStructure(String text, int i, StringBuffer out) {
  if (_numberAtLineStart.matchAsPrefix(text, i) case final number?) {
    out
      ..write(number[0])
      ..write(r'\')
      ..write(text[number.end]);
    return number.end;
  }
  if (_structureAtLineStart.matchAsPrefix(text, i) != null) {
    out
      ..write(r'\')
      ..write(text[i]);
    return i;
  }
  return null;
}

/// [text], one block's words, escaped so that `PlainDocument.parse` reads it
/// back as the same words and nothing in it reads as structure or a marker:
/// a `\` before punctuation, a `[` before a [markerWords] entry, and the
/// first character of a line that would read as structure. With
/// [atLineStart] false, [text] starts mid-line.
String escapedBodyText(String text, {bool atLineStart = true}) {
  final out = StringBuffer();
  var lineStart = atLineStart;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == _newline) {
      out.writeCharCode(unit);
      lineStart = true;
      continue;
    }
    if (lineStart) {
      if (unit == _space || unit == _tab) {
        out.writeCharCode(unit);
        continue;
      }
      lineStart = false;
      if (_escapedStructure(text, i, out) case final end?) {
        i = end;
        continue;
      }
    }
    if (unit == _backslash &&
        i + 1 < text.length &&
        isAsciiPunctuation(text.codeUnitAt(i + 1))) {
      out.write(r'\\');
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

/// [text] as it sits inside one of the reader's markers, which ends at its
/// first unescaped `]`: every `\` and `]` escaped, a `[` before a
/// [markerWords] entry escaped, and after a line break, the first character
/// of a line that would read as structure.
String escapedMarkerText(String text) {
  final out = StringBuffer();
  var lineStart = false;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == _newline) {
      out.writeCharCode(unit);
      lineStart = true;
      continue;
    }
    if (lineStart) {
      if (unit == _space || unit == _tab) {
        out.writeCharCode(unit);
        continue;
      }
      lineStart = false;
      if (_escapedStructure(text, i, out) case final end?) {
        i = end;
        continue;
      }
    }
    if (unit == _backslash || unit == _closeBracket) {
      out
        ..write(r'\')
        ..writeCharCode(unit);
    } else if (unit == _openBracket && _startsMarker(text, i)) {
      out.write(r'\[');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

const _tab = 0x09;
const _newline = 0x0A;
const _space = 0x20;
const _backslash = 0x5C;
const _openBracket = 0x5B;
const _closeBracket = 0x5D;
