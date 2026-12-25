import 'package:is_content_id/is_content_id.dart' show ObjectId;
import 'package:is_docx_module/is_docx_module.dart'
    show backslashEscapingSentence, maxWindowChars;
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    show Args, FetchedFileStdin, ProgramName;
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart';

import 'expressions.dart';
import 'host_text.dart';

/// `read_docx`: a run of the `docx_to_text` program on a fetched `.docx`,
/// named by its sha256, giving back the first [windowChars] characters of
/// its text and its length. The window is fixed: the model can't yet ask
/// for an offset or a size, which wait on an expression that writes a whole
/// number as text. It reaches no network: fetching the file is another
/// tool's, which [fileFrom] may name.
final class ReadDocxTool {
  const ReadDocxTool._(this.windowChars, this.fileFrom);

  /// The tool, or null unless 1 <= [windowChars] <= [maxWindowChars], the
  /// most the reader cuts. A flight rule's grant for the run must allow
  /// `--max-chars` of [windowChars] and a text window at least that long.
  static ReadDocxTool? of({required int windowChars, HostSentence? fileFrom}) =>
      windowChars >= 1 && windowChars <= maxWindowChars
      ? ReadDocxTool._(windowChars, fileFrom)
      : null;

  /// The tool's name, as the model calls it.
  static final name = ToolName.of('read_docx');

  /// The program the run starts.
  static final program = ProgramName.parse('docx_to_text')!;

  /// How many characters of the text each call gives back, from the start.
  final int windowChars;

  /// A sentence the host adds saying where a document's sha256 comes from.
  final HostSentence? fileFrom;

  String get description =>
      'Reads a Word document that has been fetched to a file, by its '
      'sha256, as text in light Markdown. ${sentenceBefore(fileFrom)}'
      'It gives back at most the first $windowChars characters, with the '
      "document's length in characters; when the length is more, say that "
      'you read only the start. It keeps headings, lists, tables, footnotes '
      'and text boxes. A part it cannot show as words is marked where it '
      'sits, such as a comment, an equation, a chart, an image or a tracked '
      'change. Their content is not included, and a header or footer is not '
      'read, so say so when an answer might depend on one. '
      '$backslashEscapingSentence';

  Input<String> get input => Input.field(
    Field(
      const VouchedText.constant(_sha256Field),
      Schema.string(
        minLength: const VouchedNumber.constant(_sha256Length),
        maxLength: const VouchedNumber.constant(_sha256Length),
      ),
      description:
          "The fetched document's sha256, in lower-case hex, as the tool "
          'that fetched it gave it.',
    ),
  );

  /// What the run is given: `--offset 0 --max-chars` [windowChars], and the
  /// fetched file named by the call's `sha256` as standard input, each
  /// field but the sha256 spelled by [Args.toJson].
  Expression get args {
    final placeholder = Args.parse([
      '--offset',
      '0',
      '--max-chars',
      '$windowChars',
    ], stdin: FetchedFileStdin(ObjectId.parse(_zeroSha256)!))!;
    final fields = placeholder.toJson();
    final stdin = placeholder.stdin.toJson();
    return record({
      for (final MapEntry(:key, :value) in fields.entries) key: constant(value),
      _stdinKey: record({
        for (final MapEntry(:key, :value) in stdin.entries)
          key: key == _sha256Key ? parameter(_sha256) : constant(value),
      }),
    });
  }

  /// The tool as data: each call proposes a run of [program] with [args].
  OneActionTool get definition => OneActionTool.run(
    name: name,
    description: description,
    input: input,
    program: program,
    actionInput: args,
  );
}

const _sha256Field = 'sha256';
final _sha256 = ParameterName.of(_sha256Field);
const _sha256Length = 64;
final _zeroSha256 = '0' * _sha256Length;

/// The field of [Args]'s JSON that holds standard input, and the field of a
/// fetched file's that names it.
const _stdinKey = 'stdin';
const _sha256Key = 'sha256';
