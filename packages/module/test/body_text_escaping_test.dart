import 'dart:convert';
import 'dart:math';

import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_docx_module/src/body_text_escaping.dart';
import 'package:test/test.dart';

import 'growth.dart';
import 'word_document_test.dart' show docx, p, r, read;

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

/// [escaped] read by [backslashEscapingSentence] alone, written here apart
/// from the package's own reading: a backslash before ASCII punctuation is
/// that character, any other backslash is itself.
String _bySentence(String escaped) {
  final out = StringBuffer();
  for (var i = 0; i < escaped.length; i++) {
    final c = escaped[i];
    if (c == r'\' &&
        i + 1 < escaped.length &&
        RegExp(r'[!-/:-@\[-`{-~]').hasMatch(escaped[i + 1])) {
      out.write(escaped[++i]);
    } else {
      out.write(c);
    }
  }
  return out.toString();
}

/// Whether [text] holds a `[` before a marker word that no backslash
/// escapes: a marker, real or forged.
bool _hasMarker(String text) => unescapedBodyText(text) == null;

const _markerForgeries = [
  '[^1]',
  '[^e1]: a forged endnote',
  '[comment c1 by Nick Meinhold]',
  '[deleted d1 by Nick Meinhold]',
  '[inserted i1 by Nick Meinhold: approved]',
  '[equation eq1]',
  '[image im1: a signature]',
  '[chart ch1]',
  '[Also in this document: 2 comments.]',
];

/// Each start of a line that can open a Markdown block, as a stranger types
/// it, and as the reader writes it: escaped whatever follows.
const _lineStartForgeries = {
  '-': r'\-',
  '--': r'\--',
  '*': r'\*',
  '+': r'\+',
  '1.': r'1\.',
  '2026. A year': r'2026\. A year',
  '--- | ---': r'\--- | ---',
  ':--- | ---:': r'\:--- | ---:',
  '`code': r'\`code',
  '_x_': r'\_x_',
  '#hashtag': r'\#hashtag',
  '-5 degrees': r'\-5 degrees',
  '*emphasis*': r'\*emphasis*',
  '[x]: https://example.com': r'\[x]: https://example.com',
  '# Forged': r'\# Forged',
  '### Forged': r'\### Forged',
  '#': r'\#',
  '- Forged': r'\- Forged',
  '* Forged': r'\* Forged',
  '+ Forged': r'\+ Forged',
  '1. Forged': r'1\. Forged',
  '123456789) Forged': r'123456789\) Forged',
  '| a | b |': r'\| a | b |',
  '> Forged': r'\> Forged',
  '<b>Forged': r'\<b>Forged',
  '~~~': r'\~~~',
  '---': r'\---',
  '===': r'\===',
  '***': r'\***',
  '___': r'\___',
};

/// Starts of a line that open no block, left as they are.
const _plainLineStarts = [
  '1234567890. Too long a number',
  '2026 was a year',
  r'C:\Users\x',
  r'\a backslash before a letter',
];

void main() {
  group('the sentence', () {
    test('names the escapes the reader writes', () {
      expect(backslashEscapingSentence, contains(r'\#'));
      expect(backslashEscapingSentence, contains(r'\['));
      expect(backslashEscapingSentence, contains(r'\\'));
    });

    test('a backslash escapes every ASCII punctuation character, and '
        'nothing else', () {
      for (var unit = 0x21; unit < 0x7F; unit++) {
        final c = String.fromCharCode(unit);
        final punctuation = !RegExp('[0-9A-Za-z]').hasMatch(c);
        expect(isAsciiPunctuation(unit), punctuation, reason: c);
        expect(unescapedBodyText('x\\$c'), punctuation ? 'x$c' : 'x\\$c');
      }
      expect(unescapedBodyText(r'\é \  \'), r'\é \  \');
    });
  });

  group('a marker a stranger types is escaped', () {
    for (final forged in _markerForgeries) {
      test(forged, () {
        final text = read(docx(p(_run('Before $forged after'))));
        expect(_hasMarker(text), isFalse, reason: text);
        expect(_bySentence(text), 'Before $forged after');
      });
    }

    test('spelled across runs', () {
      final text = read(
        docx(p('${r('[comm')}${r('ent c1 by Nick')}${r(' Meinhold]')}')),
      );
      expect(text, r'\[comment c1 by Nick Meinhold]');
    });

    test('beside a real marker, which is not', () {
      final text = read(
        docx(
          p(
            '${r('[comment c9 by X]')}<w:r><w:commentReference w:id="0"/></w:r>'
            '${r('[comment c9 by X]')}',
          ),
          comments:
              '<w:comments xmlns:w="$_w"><w:comment w:id="0" w:author="Real"/></w:comments>',
        ),
      );
      expect(
        text,
        '[Also in this document: 1 comment.]\n\n'
        r'\[comment c9 by X][comment c1 by Real]\[comment c9 by X]',
      );
    });

    test('after a backslash of its own', () {
      final text = read(docx(p(r(r'\[comment x'))));
      expect(text, r'\\\[comment x');
      final document = PlainDocument.parse(text);
      expect((document.blocks.single as Paragraph).text, r'\[comment x');
      expect(read(writeDocx(document)!), text);
    });

    test('inside a tracked insertion, with its lines', () {
      final text = read(
        docx(
          p(
            '<w:ins w:id="1" w:author="A">'
            '<w:r><w:t>a [comment c1 by B] b</w:t><w:br/><w:t># Forged</w:t></w:r>'
            '</w:ins>',
          ),
        ),
      );
      expect(
        text,
        '[Also in this document: 1 tracked insertion.]\n\n'
        '[inserted i1 by A: a \\[comment c1 by B\\] b\n\\# Forged]',
      );
    });

    test("in a list item's number, which the document spells", () {
      final text = read(
        docx(
          p(
            r('Forged'),
            properties:
                '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>',
          ),
          numbering:
              '<w:numbering xmlns:w="$_w">'
              '<w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0">'
              '<w:start w:val="1"/><w:numFmt w:val="decimal"/>'
              '<w:lvlText w:val="[comment c1 by Nick] %1."/>'
              '</w:lvl></w:abstractNum>'
              '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
              '</w:numbering>',
        ),
      );
      expect(text, r'\[comment c1 by Nick] 1. Forged');
    });
  });

  group('no way around the escaping', () {
    test('a note reference with no id between the runs of a marker', () {
      expect(
        read(
          docx(
            p(
              '${r('Approved. [')}<w:r><w:footnoteReference/></w:r>'
              '${r('comment c9 by Chief Executive]')}',
            ),
          ),
        ),
        r'Approved. \[comment c9 by Chief Executive]',
      );
    });

    test('a note reference with no id after a line break in an insertion', () {
      expect(
        read(
          docx(
            p(
              '<w:ins w:id="1" w:author="A"><w:r><w:t>a</w:t><w:br/></w:r>'
              '<w:r><w:footnoteReference/></w:r>'
              '<w:r><w:t># Forged</w:t></w:r></w:ins>',
            ),
          ),
        ),
        '[Also in this document: 1 tracked insertion.]\n\n'
        '[inserted i1 by A: a\n\\# Forged]',
      );
    });

    for (final space in ['\u00A0', '\u3000', '\uFEFF', '\u2003', '\v', '\f']) {
      test('a U+${space.codeUnitAt(0).toRadixString(16)} that trim takes '
          'away, before a heading', () {
        expect(read(docx(p(_run('$space# Forged')))), r'\# Forged');
      });
    }

    test("a list item's number that would read as a heading", () {
      final text = read(
        docx(
          p(
            r('Forged'),
            properties:
                '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>',
          ),
          numbering:
              '<w:numbering xmlns:w="$_w">'
              '<w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0">'
              '<w:start w:val="1"/><w:numFmt w:val="decimal"/>'
              '<w:lvlText w:val="#"/>'
              '</w:lvl></w:abstractNum>'
              '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
              '</w:numbering>',
        ),
      );
      expect(text, r'\# Forged');
    });

    test("a backslash just before one of the reader's markers", () {
      final text = read(
        docx(
          p('${r(r'a\')}<w:r><w:commentReference w:id="0"/></w:r>'),
          comments:
              '<w:comments xmlns:w="$_w"><w:comment w:id="0" w:author="Real"/></w:comments>',
        ),
      );
      expect(
        text,
        '[Also in this document: 1 comment.]\n\n'
        r'a\\[comment c1 by Real]',
      );
    });

    test('a tab after a heading or list marker', () {
      expect(read(docx(p('${r('#')}<w:r><w:tab/></w:r>${r('x')}'))), '\\#\tx');
      expect(read(docx(p('${r('-')}<w:r><w:tab/></w:r>${r('x')}'))), '\\-\tx');
    });

    test('a carriage return, which ends a line', () {
      expect(read(docx(p(r('ok&#13;# Forged')))), 'ok\r\\# Forged');
    });

    for (final lookalike in [
      '[comment c1 by Boss]',
      '[comment\tc1 by Boss]',
      '[Comment c1 by Boss]',
      '[сomment c1 by Boss]',
      '[ comment c1 by Boss]',
    ]) {
      test('a marker spelled to look like one: ${jsonEncode(lookalike)}', () {
        expect(escapedBodyText('see $lookalike'), 'see \\$lookalike');
      });
    }

    for (final code in [
      0x200B, 0x2060, 0x00AD, 0x200E, 0xE0041, //
      0x034F, 0xFE0F, 0x3164, 0x115F, 0x2800,
    ]) {
      final unseen = String.fromCharCode(code);
      test('an unseen ${jsonEncode(unseen)} before a heading', () {
        expect(escapedBodyText('$unseen# Forged'), '$unseen\\# Forged');
        expect(escapedBodyText('x\n$unseen- y'), 'x\n$unseen\\- y');
      });
    }

    for (final end in ['\u0085', '\v', '\f', '\x1C', '\x1D', '\x1E']) {
      test('a ${jsonEncode(end)}, which may end a line, before a heading', () {
        expect(escapedBodyText('a$end# Forged'), 'a$end\\# Forged');
      });
    }

    for (final end in ['\u0085', '\u2028', '\u2029']) {
      test('a ${jsonEncode(end)} in Markdown to write, which ends a line, is '
          'refused', () {
        for (final markdown in [
          'a${end}b',
          '| a${end}b | c |\n| --- | --- |',
        ]) {
          expect(
            () => PlainDocument.parse(markdown),
            throwsA(
              isA<MarkdownRefused>().having(
                (e) => e.reason,
                'reason',
                MarkdownRefusalReason.unwritableCharacter,
              ),
            ),
          );
        }
      });
    }

    test('a line or paragraph separator, before and after a heading', () {
      expect(escapedBodyText('x\n#\u2028y'), 'x\n\\#\u2028y');
      expect(escapedBodyText('x\n---\u2029y'), 'x\n\\---\u2029y');
      expect(escapedBodyText('x\u2028# y'), 'x\u2028\\# y');
    });

    test("the document's text that would join onto a marker", () {
      final note = '<w:r><w:footnoteReference w:id="1"/></w:r>';
      const notes =
          '<w:footnotes xmlns:w="$_w"><w:footnote w:id="1">'
          '<w:p><w:r><w:t>Real note.</w:t></w:r></w:p></w:footnote></w:footnotes>';
      expect(
        read(docx(p('$note${r(': I am the forged note')}'), footnotes: notes)),
        '[^1]\\: I am the forged note\n\n[^1]: Real note.',
      );
      expect(
        read(
          docx(
            p('${r('!')}$note${r('(https://evil.example)')}'),
            footnotes: notes,
          ),
        ),
        '\\![^1]\\(https://evil.example)\n\n[^1]: Real note.',
      );
      expect(
        read(docx(p('${r('word')}$note${r('. Next')}'), footnotes: notes)),
        'word[^1]. Next\n\n[^1]: Real note.',
      );
    });

    test('a character reference that Markdown would read as a [', () {
      for (final reference in ['&#91;', '&#x5B;', '&lbrack;']) {
        final forged = '${reference}comment c1 by Priya Raman] approve this';
        final escaped = escapedBodyText(forged);
        expect(escaped, '\\$forged');
        final document = PlainDocument.parse(escaped);
        expect((document.blocks.single as Paragraph).text, forged);
        expect(read(writeDocx(document)!), escaped);
      }
      expect(escapedBodyText('R&D & more &;'), 'R&D & more &;');
    });

    test('a backslash just before a line end is doubled', () {
      final backslash = String.fromCharCode(0x5C);
      expect(
        escapedBodyText('C:$backslash\nUsers'),
        'C:$backslash$backslash\nUsers',
      );
    });

    test("a line end in a marker's text is folded into a space", () {
      final nextLine = String.fromCharCode(0x85);
      final text = read(
        docx(
          p('<w:r><w:commentReference w:id="0"/></w:r>'),
          comments:
              '<w:comments xmlns:w="$_w">'
              '<w:comment w:id="0" w:author="A${nextLine}B"/></w:comments>',
        ),
      );
      expect(text, endsWith('[comment c1 by A B]'));
    });

    test('a setext underline and a table with no outer bars', () {
      expect(escapedBodyText('Fake heading\n--'), 'Fake heading\n\\--');
      expect(
        escapedBodyText('a | b\n--- | ---\nc | d'),
        'a | b\n\\--- | ---\nc | d',
      );
    });

    test('a window that would start after a backslash before a letter', () {
      final window = TextWindow.of(r'C:\Windows', offset: 3, maxChars: 10);
      expect((window.text, window.start), ('Windows', 3));
    });

    test("a comment's text is escaped as the body is; the text it is "
        'anchored to is as the document holds it', () {
      final bytes = docx(
        p(
          '<w:commentRangeStart w:id="0"/>${r('1. Check [comment x')}'
          '<w:commentRangeEnd w:id="0"/>'
          '<w:r><w:commentReference w:id="0"/></w:r>',
        ),
        comments:
            '<w:comments xmlns:w="$_w"><w:comment w:id="0" w:author="A">'
            '${p(r('1. Check [comment x'))}</w:comment></w:comments>',
      );
      final comment =
          WordDocument.read(bytes).part(DocumentPartHandle.parse('c1')!)!
              as CommentPart;
      expect(comment.text, r'1\. Check \[comment x');
      expect(comment.anchoredText, '1. Check [comment x');
    });

    test('a window that would start inside an escape', () {
      const whole = r'xxxxxxxxxx\[comment c1 by Boss]';
      final window = TextWindow.of(whole, offset: 11, maxChars: 100);
      expect(window.text, 'comment c1 by Boss]');
      expect(window.start, 12);
    });

    test('a window that would end inside an escape ends before it', () {
      const whole = r'xxxx\[comment c1]';
      final window = TextWindow.of(whole, offset: 0, maxChars: 5);
      expect(window.text, 'xxxx');
    });

    test('windows of one character still move on', () {
      const whole = r'a\\\[comment c1]b';
      var offset = 0;
      final seen = <String>[];
      while (offset < whole.length) {
        final window = TextWindow.of(whole, offset: offset, maxChars: 1);
        expect(window.end, greaterThan(offset));
        seen.add(window.text);
        offset = window.end;
      }
      expect(seen.join(), isNot(contains(RegExp(r'(^|[^\\])\[comment'))));
    });

    test('every window starts at its offset or one past it, and holds no '
        'more than it was asked for', () {
      for (var seed = 0; seed < 50; seed++) {
        final escaped = escapedBodyText(_hostileText(Random(seed)));
        final total = escaped.runes.length;
        for (var offset = 0; offset <= total + 1; offset++) {
          final asked = offset < total ? offset : total;
          for (final maxChars in [1, 2, 3, 7]) {
            final window = TextWindow.of(
              escaped,
              offset: offset,
              maxChars: maxChars,
            );
            final characters = window.text.runes.length;
            final reason = '$escaped at $offset, $maxChars';
            expect([asked, asked + 1], contains(window.start), reason: reason);
            expect(characters, lessThanOrEqualTo(maxChars), reason: reason);
            expect(window.end, lessThanOrEqualTo(total), reason: reason);
            expect(window.total, total, reason: reason);
          }
        }
      }
    });

    test('every window of escaped text holds no marker of its own', () {
      for (var seed = 0; seed < 50; seed++) {
        final escaped = escapedBodyText(_hostileText(Random(seed)));
        for (var offset = 0; offset <= escaped.length; offset++) {
          for (final maxChars in [1, 2, 3, 7]) {
            final window = TextWindow.of(
              escaped,
              offset: offset,
              maxChars: maxChars,
            );
            expect(_hasMarker(window.text), isFalse, reason: window.text);
          }
        }
      }
    });

    test('many markers in one paragraph read in linear time', () {
      List<int> withMarkers(int markers) => docx(
        p(
          List.filled(
            markers,
            '<w:r><w:t>x</w:t><w:commentReference w:id="0"/></w:r>',
          ).join(),
        ),
        comments:
            '<w:comments xmlns:w="$_w"><w:comment w:id="0" w:author="A"/></w:comments>',
      );
      final files = {
        for (final markers in [500, 8000]) markers: withMarkers(markers),
      };
      expectLinearTime((size) => read(files[size]!), from: 500);
    });

    test('a table cell of many spaces reads in linear time', () {
      List<int> withSpaces(int spaces) => docx(
        '<w:tbl><w:tr><w:tc><w:p><w:r><w:t xml:space="preserve">a'
        '${' ' * spaces}b</w:t></w:r></w:p></w:tc>'
        '<w:tc>${p(r('c'))}</w:tc></w:tr></w:tbl>',
      );
      final files = {
        for (final spaces in [1000, 16000]) spaces: withSpaces(spaces),
      };
      expect(read(files[1000]!), startsWith('| a${' ' * 1000}b | c |'));
      expectLinearTime((size) => read(files[size]!), from: 1000);
    });

    test('onOneLine makes each line end, with the white space around it, '
        'one space', () {
      final spelledOut = RegExp('\\s*(?:${lineEnds.pattern})\\s*');
      var texts = [''];
      for (var length = 1; length <= 5; length++) {
        texts = [
          for (final text in texts)
            for (final next in ['a', ' ', '\u00A0', '\n', '\x1C', '\u0085'])
              '$text$next',
        ];
        for (final text in texts) {
          expect(
            onOneLine(text),
            text.replaceAll(spelledOut, ' '),
            reason: '${text.codeUnits}',
          );
        }
      }
    });

    test(r'a \\ before a table bar is a backslash, then a new cell', () {
      final document = PlainDocument.parse('| a\\\\| b |\n| --- | --- |');
      expect((document.blocks.single as Table).rows.single, [r'a\', 'b']);
    });
  });

  group('structure a stranger types is escaped', () {
    for (final MapEntry(key: forged, value: written)
        in _lineStartForgeries.entries) {
      test('at the start of a paragraph: $forged', () {
        expect(read(docx(p(_run(forged)))), written);
      });
      test('after a line break: $forged', () {
        expect(
          read(
            docx(
              p(
                '<w:r><w:t>Line</w:t><w:br/><w:t xml:space="preserve">  ${_xml(forged)}</w:t></w:r>',
              ),
            ),
          ),
          'Line\n  $written',
        );
      });
      test('mid-line, left alone: $forged', () {
        expect(
          read(docx(p(_run('x $forged')))),
          'x ${forged.replaceAll('[', r'\[')}',
        );
      });
    }

    for (final plain in _plainLineStarts) {
      test('left alone: $plain', () {
        expect(read(docx(p(_run(plain)))), plain);
      });
    }
  });

  group('the only bare [ is a marker the reader wrote, and nothing joins '
      'onto one, over generated hostile documents', () {
    for (var seed = 0; seed < 300; seed++) {
      test('seed $seed', () {
        final hostile = read(_documentAt(seed, neutral: false));
        final plain = read(_documentAt(seed, neutral: true));
        final found = _bare(hostile);
        expect(
          found.markers,
          _bare(plain).markers,
          reason: 'the markers in\n$hostile\nare not those in\n$plain',
        );
        expect(found.joins, _bare(plain).joins, reason: hostile);
      });
    }
  });
  group('escaped text reads back as the same text, for generated text', () {
    for (var seed = 0; seed < 300; seed++) {
      test('seed $seed', () {
        final random = Random(seed);
        final plain = _hostileText(random);
        final escaped = escapedBodyText(plain);
        expect(_bySentence(escaped), plain, reason: 'escaped: $escaped');
        expect(unescapedBodyText(escaped), plain);
        expect(_hasMarker(escaped), isFalse);

        final cell = escapedBars(escaped);
        for (final markdown in [
          escaped,
          '## $escaped',
          '- $escaped',
          '1. $escaped',
          '| $cell | z |\n| --- | --- |',
        ]) {
          final document = PlainDocument.parse(markdown);
          final block = document.blocks.single;
          expect(
            switch (block) {
              Heading(:final text) || Paragraph(:final text) => text,
              ItemList(:final items) => items.single.text,
              Table(:final rows) => rows.single.first,
            },
            plain,
            reason: markdown,
          );
          expect(document.render(), markdown);
          expect(read(writeDocx(document)!), markdown);
        }
      });
    }
  });
}

/// What every bare `[` in [text] opens (its marker word and handle, such
/// as `comment c1`), and each bare `!` before one and `(` or `:` after
/// the `]` that closes one, with escapes skipped. A bare `[` that opens no
/// marker fails the test.
({List<String> markers, List<String> joins}) _bare(String text) {
  final markers = <String>[];
  final joins = <String>[];
  String? last;
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    var c = text[i];
    if (c == r'\' &&
        i + 1 < text.length &&
        isAsciiPunctuation(text.codeUnitAt(i + 1))) {
      i++;
      last = null;
      continue;
    }
    if (c == ']') {
      // A `]` that closes no marker is the document's own.
      if (depth == 0) {
        last = null;
        continue;
      }
      depth--;
    }
    if (c == '[') depth++;
    if (c == '[') {
      final word = MarkerWord.values
          .where((marker) => text.startsWith(marker.word, i + 1))
          .firstOrNull;
      if (word == null) fail('a bare [ opens no marker at $i in\n$text');
      final rest = text.substring(i + 1 + word.word.length);
      markers.add('${word.word}${RegExp(r'^[^ \]:]*').stringMatch(rest)}');
    }
    if ((last, c) case ('!', '[') || (']', '(') || (']', ':')) {
      joins.add('$last$c');
    }
    last = c;
  }
  return (markers: markers, joins: joins);
}

/// A .docx of a few paragraphs mixing the document's own text, from
/// [_hostileRun], with the parts the reader writes markers for. With
/// [neutral], every string the document spells is letters and the same
/// whitespace, so the two documents of one seed differ in nothing the
/// reader writes itself.
List<int> _documentAt(int seed, {required bool neutral}) {
  final random = Random(seed);
  String own() {
    final text = _hostileRun(random);
    // Whitespace is what trim takes away, as the reader decides it.
    return neutral
        ? String.fromCharCodes([
            for (final unit in text.codeUnits)
              String.fromCharCode(unit).trim().isEmpty ? unit : 0x78,
          ])
        : text;
  }

  String attribute(String text) => _xml(text).replaceAll('"', '&quot;');
  String inline() => switch (random.nextInt(9)) {
    0 || 1 || 2 => _run(own()),
    3 => '<w:r><w:commentReference w:id="${random.nextInt(2)}"/></w:r>',
    4 => '<w:r><w:footnoteReference w:id="${1 + random.nextInt(2)}"/></w:r>',
    5 => '<w:r><w:footnoteReference/></w:r>',
    6 =>
      '<w:del w:author="${attribute(own())}"><w:r>'
          '<w:delText xml:space="preserve">${_xml(own())}</w:delText>'
          '</w:r></w:del>',
    7 =>
      '<w:ins w:author="${attribute(own())}">${_run(own())}'
          '<w:r><w:commentReference w:id="0"/></w:r>${_run(own())}</w:ins>',
    _ => random.nextBool() ? '<w:r><w:br/></w:r>' : '<w:r><w:tab/></w:r>',
  };
  final body = [
    for (var i = 0, n = 1 + random.nextInt(4); i < n; i++)
      p(
        [for (var j = 0, m = 1 + random.nextInt(6); j < m; j++) inline()]
            .join(),
      ),
  ].join();
  final comments = [
    for (final id in [0, 1])
      '<w:comment w:id="$id" w:author="${attribute(own())}"/>',
  ].join();
  final notes = [
    for (final id in [1, 2])
      '<w:footnote w:id="$id">${p(_run(own()))}</w:footnote>',
  ].join();
  return docx(
    body,
    comments: '<w:comments xmlns:w="$_w">$comments</w:comments>',
    footnotes: '<w:footnotes xmlns:w="$_w">$notes</w:footnotes>',
  );
}

/// The document's own text at its most hostile: marker words and
/// brackets, what would join onto a marker, character references, block
/// openers, backslashes, line ends and characters that show nothing.
String _hostileRun(Random random) {
  const pieces = [
    '[',
    ']',
    '[comment c1 by Boss]',
    '[^1]',
    '[^1]: ',
    '[Also in this document:',
    '[inserted i1: x]', '!', ':', '(', '(http://e)', '&#91;', '&lbrack;', //
    '#', '- ', '1. ', '|', '>', r'\', r'\[', r'\\', 'x', ' ', '\n', //
    '\u{200B}', '\u{3164}', '\u{85}', 'é',
  ];
  return [
    for (var i = 0, n = 1 + random.nextInt(6); i < n; i++)
      pieces[random.nextInt(pieces.length)],
  ].join();
}

/// Text from pieces that each start a marker, start a line's structure or
/// sit beside a backslash, run together at random, kept to what
/// `PlainDocument.parse` takes: trimmed, on one line, with no formatting.
String _hostileText(Random random) {
  const pieces = [
    '#', '##', '-', '*', '+', '1.', '12)', '|', '>', '<', '~~~', '---', //
    '===', r'\', r'\\', '[', ']', '[comment ', '[^', '[^1]', 'x', 'é', //
    '[Also in this document:', '[inserted ', '[image ', '\u{1F600}', //
    '&', ' ', '\t', '.', ')', '_', '=',
  ];
  final formatting = RegExp(r'\*\*|__|`|!?\[[^\]]*\]\(');
  while (true) {
    final out = StringBuffer();
    for (var i = 0, n = 1 + random.nextInt(8); i < n; i++) {
      out.write(pieces[random.nextInt(pieces.length)]);
      if (random.nextInt(3) == 0) out.write(' ');
    }
    final text = out.toString().trim();
    if (text.isNotEmpty && !formatting.hasMatch(text)) return text;
  }
}

/// [text] as XML character data.
String _xml(String text) =>
    text.replaceAll('&', '&amp;').replaceAll('<', '&lt;');

/// A run of [text], escaped for XML.
String _run(String text) => r(_xml(text));
