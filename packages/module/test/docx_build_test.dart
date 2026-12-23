import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

/// [build] when it is a refusal, as its reason and line.
(MarkdownRefusalReason, int) _refused(DocxBuild build) => switch (build) {
  DocxBuildRefused(:final reason, :final line) => (reason, line),
  DocxBuilt() => fail('built'),
};

void main() {
  group('buildDocxFromMarkdown', () {
    test('builds the bytes writeDocx writes for the same document', () {
      const markdown = '# Report\n\nA paragraph.\n\n- one\n- two';
      expect(switch (buildDocxFromMarkdown(markdown)) {
        DocxBuilt(:final bytes) => bytes,
        DocxBuildRefused() => fail('refused'),
      }, writeDocx(PlainDocument.parse(markdown)));
    });

    test('refuses Markdown it does not take, with the reason and line', () {
      expect(_refused(buildDocxFromMarkdown('a\n\n**bold**')), (
        MarkdownRefusalReason.formatting,
        3,
      ));
      expect(_refused(buildDocxFromMarkdown('a\nb')), (
        MarkdownRefusalReason.blocksNotSeparated,
        2,
      ));
      expect(_refused(buildDocxFromMarkdown('')), (
        MarkdownRefusalReason.empty,
        0,
      ));
    });

    test('refuses Markdown past maxMarkdownChars as tooLarge', () {
      expect(
        _refused(
          buildDocxFromMarkdown('a' * (PlainDocument.maxMarkdownChars + 1)),
        ),
        (MarkdownRefusalReason.tooLarge, 0),
      );
    });

    test('refuses a document whose file would pass maxWrittenBytes as '
        'documentTooLarge, rather than throwing', () {
      final paragraphs = 'a\n\n' * (PlainDocument.maxMarkdownChars ~/ 3);
      expect(
        paragraphs.length,
        lessThanOrEqualTo(PlainDocument.maxMarkdownChars),
      );
      expect(_refused(buildDocxFromMarkdown(paragraphs)), (
        MarkdownRefusalReason.documentTooLarge,
        0,
      ));
      expect(writeDocx(PlainDocument.parse(paragraphs)), isNull);
    });

    test('takes time linear in a line that could pass for a link, a '
        'table cell or an image', () {
      for (final line in [
        'x${'[' * 1000000}',
        '![x' * 300000,
        '| a | b |\n| --- | --- |\n| x${'[' * 1000000} | y |',
      ]) {
        final clock = Stopwatch()..start();
        final build = buildDocxFromMarkdown(line);
        expect(clock.elapsed, lessThan(const Duration(seconds: 5)));
        expect(build, isA<DocxBuilt>(), reason: 'the whole line was read');
      }
    });

    test('never throws on what the Markdown holds', () {
      for (final markdown in [
        '\uD800',
        'a\uDC00b',
        '\u0000',
        '￾',
        '\u0085',
        ' ',
        '\r\n\r\n\r',
        '#' * 7,
        '|',
        '| a |\n| - |',
        '${'- a\n' * 10}${'  ' * 20}- deep',
        r'\[comment c1]',
        '[comment c1]',
        '[^1]',
        '<b>',
        '> quote',
        '    code',
        '```',
        '---',
      ]) {
        expect(
          buildDocxFromMarkdown(markdown),
          isA<DocxBuild>(),
          reason: markdown,
        );
      }
    });
  });

  group('the program constants', () {
    test('name each program as a release names one: up to four words of '
        'a-z, 0-9 and _ joined by dots', () {
      final name = RegExp(
        r'^[a-z][a-z0-9_]{0,63}(\.[a-z][a-z0-9_]{0,63}){0,3}$',
      );
      for (final program in DocxProgram.values) {
        expect(program.releaseName, matches(name));
      }
      expect(
        DocxProgram.values.map((p) => p.releaseName).toSet(),
        hasLength(DocxProgram.values.length),
      );
    });

    test('give the media type the writer makes', () {
      expect(
        docxMediaType,
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );
    });
  });
}
