import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

void main() {
  group('reads', () {
    test('headings, paragraphs, lists and tables', () {
      final d = PlainDocument.parse(
        '# Title\n\nSome words.\n\n- one\n  1. inner\n- two\n\n'
        '| a | b |\n| --- | --- |\n| 1 | 2 |',
      );
      expect(d.blocks, hasLength(4));
      expect(d.blocks[0], isA<Heading>().having((h) => h.level, 'level', 1));
      final list = d.blocks[2] as ItemList;
      expect(list.kind, ListKind.bulleted);
      expect(list.items.first.nested?.kind, ListKind.ordered);
      expect(list.kinds, [ListKind.bulleted, ListKind.ordered]);
      expect((d.blocks[3] as Table).rows, [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });

    test('renders as the reader writes: numbers counted, "-" bullets, '
        'trimmed text, blocks a blank line apart', () {
      final d = PlainDocument.parse(
        '##   Spaced  \n\n\n7. a\n7. b\n   \nthen\n\n* x\n+ y\n\n|a|b|\n|:-|-:|\n|c\\|d||',
      );
      expect(
        d.render(),
        '## Spaced\n\n1. a\n2. b\n\nthen\n\n- x\n- y\n\n'
        '| a | b |\n| --- | --- |\n| c\\|d |  |',
      );
    });

    test('a canonical document renders back to itself', () {
      const md =
          '# Report\n\nIntro, with a tab\tand * one star.\n\n'
          '1. First\n  - point\n    1. deep\n2. Second\n\n'
          '| Name | Value \\| unit |\n| --- | --- |\n| x |  |';
      expect(PlainDocument.parse(md).render(), md);
    });

    test('takes CRLF line ends', () {
      expect(PlainDocument.parse('a\r\n\r\nb').render(), 'a\n\nb');
    });

    test('a list one level under another starts a nested list', () {
      final d = PlainDocument.parse('- a\n  - b\n  - c\n- d');
      final list = d.blocks.single as ItemList;
      expect(list.items.map((i) => i.text), ['a', 'd']);
      expect(list.items.first.nested!.items.map((i) => i.text), ['b', 'c']);
    });
  });

  group('refuses, naming the line', () {
    void refuses(String md, MarkdownRefusalReason reason, [int? line]) {
      expect(
        () => PlainDocument.parse(md),
        throwsA(
          isA<MarkdownRefused>()
              .having((e) => e.reason, 'reason', reason)
              .having((e) => e.line, 'line', line ?? anything),
        ),
      );
    }

    test('nothing', () => refuses('\n  \n', MarkdownRefusalReason.empty));
    test('too much', () {
      refuses(
        'a' * (PlainDocument.maxMarkdownChars + 1),
        MarkdownRefusalReason.tooLarge,
      );
    });
    test('two lines with no blank between them (lazy continuation)', () {
      refuses('one\ntwo', MarkdownRefusalReason.blocksNotSeparated, 2);
      refuses('# h\ntext', MarkdownRefusalReason.blocksNotSeparated, 2);
      refuses('- a\ntext', MarkdownRefusalReason.blocksNotSeparated, 2);
    });
    test('a setext heading', () {
      refuses('Title\n\n===', MarkdownRefusalReason.ruleOrUnderline, 3);
    });
    test('a thematic break', () {
      refuses('---', MarkdownRefusalReason.ruleOrUnderline, 1);
      refuses(
        '* * *'.replaceAll(' ', ''),
        MarkdownRefusalReason.ruleOrUnderline,
      );
    });
    test('code', () {
      refuses('```\nx\n```', MarkdownRefusalReason.code, 1);
      refuses('    indented', MarkdownRefusalReason.code, 1);
      refuses('a `b` c', MarkdownRefusalReason.formatting, 1);
    });
    test('a list right after another list', () {
      refuses('- a\n\n1. b', MarkdownRefusalReason.listsNotSeparated, 3);
    });
    test('a quote', () => refuses('> q', MarkdownRefusalReason.quote, 1));
    test('HTML', () => refuses('<b>x</b>', MarkdownRefusalReason.html, 1));
    test('bold, italic by underscores, links and images', () {
      refuses('a **b** c', MarkdownRefusalReason.formatting);
      refuses('a __b__ c', MarkdownRefusalReason.formatting);
      refuses('see [here](http://x)', MarkdownRefusalReason.formatting);
      refuses('![alt](x.png)', MarkdownRefusalReason.formatting);
    });
    test('seven #', () {
      refuses('####### deep', MarkdownRefusalReason.headingTooDeep, 1);
    });
    test('a heading or item with no words', () {
      refuses('#', MarkdownRefusalReason.emptyText, 1);
      refuses('-  ', MarkdownRefusalReason.emptyText, 1);
    });
    test('characters a .docx cannot hold', () {
      refuses('a\u0007b', MarkdownRefusalReason.unwritableCharacter, 1);
      refuses('a﷐b', MarkdownRefusalReason.unwritableCharacter, 1);
    });
    test('text the reader would show as its own marker', () {
      refuses('see [comment c1 by X]', MarkdownRefusalReason.looksLikeMarker);
      refuses('a note[^1]', MarkdownRefusalReason.looksLikeMarker);
      refuses('[image im1: a cat]', MarkdownRefusalReason.looksLikeMarker);
    });
    test('a leading space outside a list', () {
      refuses(' x', MarkdownRefusalReason.leadingSpace, 1);
    });
    test('list indents', () {
      refuses('- a\n   - b', MarkdownRefusalReason.listIndent, 2);
      refuses('- a\n    - b', MarkdownRefusalReason.listIndent, 2);
      refuses('  - a', MarkdownRefusalReason.listIndent, 1);
    });
    test('a list ten deep', () {
      final md = [for (var i = 0; i < 10; i++) '${'  ' * i}- x'].join('\n');
      refuses(md, MarkdownRefusalReason.listTooDeep, 10);
    });
    test('nine deep is read', () {
      final md = [for (var i = 0; i < 9; i++) '${'  ' * i}- x'].join('\n');
      expect(PlainDocument.parse(md).render(), md);
    });
    test('bullets and numbers at one level of a list', () {
      refuses('- a\n1. b', MarkdownRefusalReason.listKindsMixed, 2);
      refuses(
        '- a\n  1. b\n- c\n  - d',
        MarkdownRefusalReason.listKindsMixed,
        4,
      );
    });
    test('tables', () {
      refuses(
        '| a | b |\n| c | d |',
        MarkdownRefusalReason.tableWithoutSeparator,
        2,
      );
      refuses('| a | b |', MarkdownRefusalReason.tableWithoutSeparator, 1);
      refuses('| a | b |\n| --- |', MarkdownRefusalReason.tableRowWidth, 2);
      refuses(
        '| a | b |\n| --- | --- |\n| c |',
        MarkdownRefusalReason.tableRowWidth,
        3,
      );
      refuses('| a |\n| --- |', MarkdownRefusalReason.tableOneColumn, 1);
    });
  });
}
