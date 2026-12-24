import 'package:is_docx_module/is_docx_module.dart'
    show ItemList, backslashEscapingSentence;
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    show Args, ProgramName, TextStdin;
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    show Expression, ParameterName, Text;

import 'expressions.dart';
import 'host_text.dart';

/// The most Markdown `write_docx` takes, in code points: the longest text
/// a tool's expression can hold.
const writeDocxMostMarkdown = Text.maxLength;

/// `write_docx`: a run of the `markdown_to_docx` program with the model's
/// Markdown as standard input. Its `.docx` is kept, by the flight rule's
/// route, as a built file named by its sha256; a refusal is one closed
/// identifier and a line. It reaches no network: sending the file is
/// another tool's, which [afterwards] may name.
final class WriteDocxTool {
  const WriteDocxTool({this.afterwards});

  /// The tool's name, as the model calls it.
  static final name = ToolName.of('write_docx');

  /// The program the run starts.
  static final program = ProgramName.parse('markdown_to_docx')!;

  /// The tool as data: each call proposes a run of [program] with [args].
  OneActionTool get definition => OneActionTool.run(
    name: name,
    description: description,
    input: input,
    program: program,
    actionInput: args,
  );

  /// A sentence the host adds after what the tool gives back.
  final HostSentence? afterwards;

  String get description =>
      'Writes a Word document from Markdown and keeps it as a file named '
      'by its sha256, which it gives back. ${sentenceBefore(afterwards)}'
      'Only this light Markdown is written, and anything else is refused '
      'with the line it is on. Blocks are a blank line apart. A heading is '
      'one line of 1 to 6 # and a space. A paragraph is one line. A list is '
      'consecutive lines of items starting "- " or "1. ", each level '
      'indented two spaces more than the one above, at most '
      '${ItemList.maxDepth} levels, with bullets and numbers not mixed at '
      'one level; two lists need a paragraph between them. A table is '
      'consecutive lines of "| a | b |", at least two columns, with a '
      '"| --- | --- |" line after the first. There is no bold, italic, '
      'code, link, image, quote, HTML or horizontal rule, escaped or not. '
      r'A reader marker such as [comment c1] or [^1] must be escaped as '
      r'\[comment c1]. '
      '$backslashEscapingSentence';

  Input<String> get input => Input.field(
    Field(
      const VouchedText.constant(_markdownField),
      Schema.string(
        minLength: const VouchedNumber.constant(1),
        maxLength: const VouchedNumber.constant(writeDocxMostMarkdown),
      ),
      description: "The document's text, in the light Markdown above.",
    ),
  );

  /// What the run is given: no arguments, and the call's `markdown` as
  /// standard input, each field but the text spelled by [Args.toJson].
  Expression get args {
    final placeholder = Args.parse(const [], stdin: TextStdin.parse('')!)!;
    final fields = placeholder.toJson();
    final stdin = placeholder.stdin.toJson();
    return record({
      for (final MapEntry(:key, :value) in fields.entries) key: constant(value),
      _stdinKey: record({
        for (final MapEntry(:key, :value) in stdin.entries)
          key: constant(value),
        _textKey: parameter(_markdown),
      }),
    });
  }
}

const _markdownField = 'markdown';
final _markdown = ParameterName.of(_markdownField);

/// The fields of [Args]'s JSON that hold standard input, and its text.
const _stdinKey = 'stdin';
const _textKey = 'text';
