import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

/// What the reader gives back for the document [markdown] parses to, once
/// written as a `.docx`.
String readBack(String markdown) =>
    WordDocument.read(writeDocx(PlainDocument.parse(markdown))!).text;

void main() {
  test('each shape reads back as it was written', () {
    for (final md in [
      'Just a paragraph.',
      '# One\n\n## Two\n\n### Three\n\n#### Four\n\n##### Five\n\n###### Six',
      '1. a\n2. b\n  1. c\n  2. d\n3. e',
      '- a\n  - b\n    - c\n- d',
      '1. a\n  - b\n2. c',
      '| H1 | H2 | H3 |\n| --- | --- | --- |\n| a | b\\|c |  |',
      'Tab\there & <angle> "quotes" \u{1F600} * star # hash 1. num',
    ]) {
      expect(readBack(md), md, reason: md);
    }
  });

  test('each list numbers from 1', () {
    expect(
      readBack('1. a\n2. b\n\nbetween\n\n1. c'),
      '1. a\n2. b\n\nbetween\n\n1. c',
    );
  });

  test('two tables in a row stay two tables', () {
    const md = '| a | b |\n| --- | --- |\n\n| c | d |\n| --- | --- |';
    expect(readBack(md), md);
  });

  test('the same document gives the same bytes', () {
    const md = '# T\n\n- a\n\n| x | y |\n| --- | --- |';
    expect(
      writeDocx(PlainDocument.parse(md))!,
      writeDocx(PlainDocument.parse(md))!,
    );
  });

  test('every entry is stored, dated 1980-01-01, with no extra field', () {
    final bytes = writeDocx(PlainDocument.parse('x'))!;
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    expect(archive.files.map((f) => f.name), [
      '[Content_Types].xml',
      '_rels/.rels',
      'word/document.xml',
      'word/_rels/document.xml.rels',
      'word/styles.xml',
      'word/numbering.xml',
    ]);
    for (final file in archive.files) {
      final stored = file.rawContent! as ZipFile;
      expect(stored.compressionMethod, CompressionType.none, reason: file.name);
      expect(stored.compressedSize, file.size, reason: file.name);
      expect(stored.lastModFileDate, 0x21, reason: file.name);
      expect(stored.lastModFileTime, 0, reason: file.name);
      expect(stored.extraField, isEmpty, reason: file.name);
    }
  });

  test('the system unzip finds no fault', () async {
    final unzip = await _which('unzip');
    if (unzip == null) return markTestSkipped('no unzip on this machine');
    final dir = await Directory.systemTemp.createTemp('docx_writer');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/w.docx');
    await file.writeAsBytes(
      writeDocx(PlainDocument.parse('# A\n\n- b\n\n| c | d |\n| --- | --- |'))!,
    );
    final result = await Process.run(unzip, ['-t', file.path]);
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });

  test('the writer version is the package version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\nversion: $docxModuleVersion\n'));
  });

  group('read(write(doc)) == render(doc), for generated documents', () {
    for (var seed = 0; seed < 300; seed++) {
      test('seed $seed', () {
        final md = _Generator(Random(seed)).document();
        final document = PlainDocument.parse(md);
        expect(document.render(), md, reason: 'the generator writes canonical');
        final bytes = writeDocx(document)!;
        expect(WordDocument.read(bytes).text, document.render());
        _expectStrictXml(bytes);
      });
    }
  });
}

/// The characters that open a block, but for a backtick, which parse
/// refuses as formatting even escaped.
const _opener = '#-*+|><=_~:[';

/// Canonical light Markdown, at random: text with the characters most
/// likely to break a writer or a reader (XML's specials, tabs, pipes,
/// emoji, marker-like brackets that are not markers, and the starts of
/// other blocks, in the middle of a line).
final class _Generator {
  _Generator(this._random);

  final Random _random;

  static const _pieces = [
    'word',
    'Two words',
    '&',
    '<',
    '>',
    '"',
    "'",
    '\t',
    '*',
    '#',
    '1.',
    '- ',
    r'\[x]',
    r'\[note',
    r'\\\[',
    '\u{1F600}',
    'é',
    ' ',
    '中',
    r'\',
    '%1',
  ];

  /// Blocks a blank line apart, with a paragraph between two lists, which
  /// the reader would otherwise show as one.
  String document() {
    final blocks = <String>[];
    var lastWasList = false;
    for (var i = 0, n = 1 + _random.nextInt(6); i < n; i++) {
      final (block, isList) = _block();
      if (isList && lastWasList) blocks.add(_text());
      blocks.add(block);
      lastWasList = isList;
    }
    return blocks.join('\n\n');
  }

  (String, bool) _block() => switch (_random.nextInt(4)) {
    0 => ('${'#' * (1 + _random.nextInt(6))} ${_text()}', false),
    1 => (_text(), false),
    2 => (_list(0, ListKind.values[_random.nextInt(2)], {}).join('\n'), true),
    _ => (_table(), false),
  };

  /// Words that start and end with a letter, so nothing trims or reads as
  /// the start of another block.
  String _text({bool inCell = false}) {
    // Sometimes a text starts with a character that opens a block, escaped
    // as the reader writes it.
    final out = StringBuffer(
      _random.nextInt(4) == 0
          ? '\\${_opener[_random.nextInt(_opener.length)]} A'
          : 'A',
    );
    for (var i = 0, n = _random.nextInt(6); i < n; i++) {
      var piece = _pieces[_random.nextInt(_pieces.length)];
      if (!inCell && piece == r'\') piece = 'b';
      out.write(' $piece');
    }
    if (inCell && _random.nextBool()) out.write(r' \| bar');
    out.write(' z');
    return out.toString();
  }

  List<String> _list(int depth, ListKind kind, Map<int, ListKind> kinds) {
    kinds.putIfAbsent(depth, () => kind);
    final lines = <String>[];
    for (var i = 0, n = 1 + _random.nextInt(3); i < n; i++) {
      final marker = kinds[depth] == ListKind.ordered ? '${i + 1}.' : '-';
      lines.add('${'  ' * depth}$marker ${_text()}');
      if (depth < 8 && _random.nextInt(3) == 0) {
        lines.addAll(
          _list(depth + 1, ListKind.values[_random.nextInt(2)], kinds),
        );
      }
    }
    return lines;
  }

  String _table() {
    final width = 2 + _random.nextInt(3);
    String row() =>
        '| ${[for (var i = 0; i < width; i++) _random.nextInt(5) == 0 ? '' : _text(inCell: true)].join(' | ')} |';
    return [
      row(),
      '| ${List.filled(width, '---').join(' | ')} |',
      for (var i = 0, n = _random.nextInt(4); i < n; i++) row(),
    ].join('\n');
  }
}

/// Each part of [docx] as a strict XML parser would take it: every `&`
/// starts an entity, and no `<` or `>` stands in text. The reader's own
/// parser takes a bare `&`, which Word refuses, so a round trip alone would
/// not catch one.
void _expectStrictXml(List<int> docx) {
  final entity = RegExp(r'&(?!(amp|lt|gt|quot|apos|#[0-9]+|#x[0-9a-fA-F]+);)');
  final strayAngle = RegExp(r'>[^<]*>|<[^>]*<');
  for (final file in ZipDecoder().decodeBytes(docx).files) {
    final xml = utf8.decode(file.content);
    expect(entity.hasMatch(xml), isFalse, reason: '${file.name}: a bare &');
    expect(
      strayAngle.hasMatch(xml),
      isFalse,
      reason: '${file.name}: a stray < or >',
    );
  }
}

Future<String?> _which(String program) async {
  final result = await Process.run('which', [program]);
  return result.exitCode == 0 ? '${result.stdout}'.trim() : null;
}
