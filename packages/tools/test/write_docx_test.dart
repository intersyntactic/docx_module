import 'dart:io';

import 'package:checked_json/checked_json.dart'
    show JsonValue, VouchedJsonValue;
import 'package:is_docx_module/is_docx_module.dart'
    show PlainDocument, backslashEscapingSentence, docxModuleVersion;
import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart';
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart'
    show OneActionTool, ProposalCheck;
import 'package:is_tool_expression_language/is_tool_expression_language.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    as tel;
import 'package:test/test.dart';

/// What [tool]'s run is given for a call with [markdown], read as the
/// program driver reads it.
Args _argsFor(WriteDocxTool tool, String markdown) => switch (evaluate(
  tool.args,
  arguments: {tel.ParameterName.of('markdown'): tel.Text(markdown)},
)) {
  Evaluated(:final value) => Args.fromJson(JsonValue.parse(value.toJson())),
  Refused(:final reason) => fail('refused: $reason'),
};

/// Markdown that uses every block the description names.
const _everyBlock =
    '# Site report\n\n'
    'One paragraph, with \\[comment c1] escaped.\n\n'
    '- one\n  - nested\n- two\n\n'
    'Between the lists.\n\n'
    '1. first\n2. second\n\n'
    '| a | b |\n| --- | --- |\n| 1 | 2 |\n\n'
    '###### Deep';

void main() {
  const tool = WriteDocxTool();

  group('write_docx runs markdown_to_docx', () {
    test('with no arguments and the Markdown as standard input', () {
      final args = _argsFor(tool, _everyBlock);
      expect(args.args, isEmpty);
      expect(switch (args.stdin) {
        TextStdin(:final text) => text,
        _ => fail('${args.stdin}'),
      }, _everyBlock);
      expect(WriteDocxTool.program.toJson(), 'markdown_to_docx');
    });

    test('naming no path, so the program reaches no file', () {
      final args = _argsFor(tool, '../../etc/passwd');
      expect(args.args, isEmpty);
      expect(
        args.toJson().raw('inFolder'),
        Args.parse(const [])!.toJson().raw('inFolder'),
      );
    });
  });

  group('write_docx as a tool definition', () {
    test('proposes a run of markdown_to_docx with its args', () {
      final definition = tool.definition;
      expect(definition.name, WriteDocxTool.name);
      expect(definition.program, WriteDocxTool.program);
      expect(definition.description, tool.description);
      final steps = definition.toJson().raw('steps');
      expect(steps, ['propose', 'run', 'markdown_to_docx', tool.args.toJson()]);
    });

    test('reads back as written', () {
      final written = tool.definition.toJson();
      final read = OneActionTool.parse(
        VouchedJsonValue.notWrittenBySender(written),
        check: ProposalCheck.none,
      );
      expect(read?.toJson().toString(), written.toString());
      expect(read?.program, WriteDocxTool.program);
    });
  });

  group('write_docx is described', () {
    test("with the docx reader's escaping sentence word for word", () {
      expect(tool.description, contains(backslashEscapingSentence));
    });

    test('with Markdown the writer takes, block for block', () {
      expect(PlainDocument.parse(_everyBlock).blocks, hasLength(7));
    });

    test('with what the host adds after what it gives back', () {
      final hinted = WriteDocxTool(
        afterwards: HostSentence.of('Send it with put_file.'),
      ).description;
      expect(
        hinted,
        contains('which it gives back. Send it with put_file. Only this'),
      );
      expect(tool.description, contains('which it gives back. Only this'));
    });

    test('as reaching no network', () {
      for (final word in ['SharePoint', 'Graph', 'http', 'fetch', 'PUT']) {
        expect(tool.description, isNot(contains(word)), reason: word);
      }
    });
  });

  test('pins the is_docx_module markdown_to_docx is built with', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\n  is_docx_module: $docxModuleVersion\n'));
  });

  test('no Markdown past what an expression holds', () {
    expect(writeDocxMostMarkdown, tel.Text.maxLength);
    expect(
      writeDocxMostMarkdown,
      lessThanOrEqualTo(PlainDocument.maxMarkdownChars),
    );
  });

  group('HostSentence', () {
    test('takes one whole sentence of the host\'s words', () {
      expect(
        HostSentence.of('Send it with put_file.')?.sentence,
        'Send it with put_file.',
      );
      expect(HostSentence.of('Café names, naïve résumé.'), isNotNull);
    });

    test('refuses what is not one whole, visible sentence on one line', () {
      for (final sentence in [
        '',
        'send it.',
        'Send it',
        ' Send it.',
        'Send it.${String.fromCharCode(0x0A)}Then read.',
        for (final hidden in [
          0x202E, // right-to-left override
          0xFE0F, // variation selector
          0xE0101, // variation selector supplement
          0x034F, // combining grapheme joiner
          0x3164, // Hangul filler
          0x2800, // blank braille pattern
          0xE000, // private use
          0x0378, // unassigned
          0xD800, // lone surrogate
        ])
          'Send${String.fromCharCode(hidden)} it.',
        '${'X' * HostSentence.maxLength}.',
      ]) {
        expect(HostSentence.of(sentence), isNull, reason: sentence);
      }
    });
  });
}
