import 'package:checked_json/checked_json.dart'
    show JsonFieldException, JsonValue, VouchedJsonValue;
import 'package:is_docx_module/is_docx_module.dart'
    show backslashEscapingSentence, maxWindowChars;
import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart';
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart'
    show OneActionTool, ProposalCheck;
import 'package:is_tool_expression_language/is_tool_expression_language.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    as tel;
import 'package:test/test.dart';

/// What [tool]'s run is given for a call with [sha256], read as the
/// program driver reads it.
Args _argsFor(ReadDocxTool tool, String sha256) => switch (evaluate(
  tool.args,
  arguments: {tel.ParameterName.of('sha256'): tel.Text(sha256)},
)) {
  Evaluated(:final value) => Args.fromJson(JsonValue.parse(value.toJson())),
  Refused(:final reason) => fail('refused: $reason'),
};

final _hash = 'ab' * 32;

void main() {
  final tool = ReadDocxTool.of(windowChars: 50000)!;

  group('read_docx runs docx_to_text', () {
    test('on the fetched file the call names, from the start', () {
      final args = _argsFor(tool, _hash);
      expect(args.args, ['--offset', '0', '--max-chars', '50000']);
      expect(switch (args.stdin) {
        FetchedFileStdin(:final file) => file.hex,
        _ => fail('${args.stdin}'),
      }, _hash);
      expect(ReadDocxTool.program.toJson(), 'docx_to_text');
    });

    test('in the root folder, naming no path', () {
      expect(
        _argsFor(tool, _hash).toJson().raw('inFolder'),
        Args.parse(const [])!.toJson().raw('inFolder'),
      );
    });

    test('and a sha256 that is not lower-case hex never makes a run', () {
      for (final bad in ['AB' * 32, 'zz' * 32, '../${'a' * 61}']) {
        expect(
          () => _argsFor(tool, bad),
          throwsA(isA<JsonFieldException>()),
          reason: bad,
        );
      }
    });
  });

  group('read_docx as a tool definition', () {
    test('proposes a run of docx_to_text with its args', () {
      final definition = tool.definition;
      expect(definition.name, ReadDocxTool.name);
      expect(definition.program, ReadDocxTool.program);
      expect(definition.toJson().raw('steps'), [
        'propose',
        'run',
        'docx_to_text',
        tool.args.toJson(),
      ]);
    });

    test('reads back as written', () {
      final written = tool.definition.toJson();
      final read = OneActionTool.parse(
        VouchedJsonValue.notWrittenBySender(written),
        check: ProposalCheck.none,
      );
      expect(read?.toJson().toString(), written.toString());
      expect(read?.program, ReadDocxTool.program);
    });

    test('takes only a 64-character sha256', () {
      expect(
        tool.input.schema.raw('properties'),
        containsPair(
          'sha256',
          allOf(containsPair('minLength', 64), containsPair('maxLength', 64)),
        ),
      );
      expect(tool.input.schema.raw('required'), ['sha256']);
    });
  });

  group('read_docx is described', () {
    test('with its window and the escaping sentence', () {
      expect(tool.description, contains('first 50000 characters'));
      expect(tool.description, contains(backslashEscapingSentence));
    });

    test('with where its sha256 comes from, when the host says', () {
      final hinted = ReadDocxTool.of(
        windowChars: 100,
        fileFrom: HostSentence.of('Fetch it first with get_document.'),
      )!.description;
      expect(
        hinted,
        contains(
          'by its sha256, as text in light Markdown. '
          'Fetch it first with get_document. It gives back',
        ),
      );
    });

    test('as reaching no network', () {
      for (final word in ['SharePoint', 'Graph', 'http', 'PUT']) {
        expect(tool.description, isNot(contains(word)), reason: word);
      }
    });
  });

  test('a window from 1 to what the reader cuts', () {
    expect(ReadDocxTool.of(windowChars: 0), isNull);
    expect(ReadDocxTool.of(windowChars: 1), isNotNull);
    expect(ReadDocxTool.of(windowChars: maxWindowChars), isNotNull);
    expect(ReadDocxTool.of(windowChars: maxWindowChars + 1), isNull);
  });
}
