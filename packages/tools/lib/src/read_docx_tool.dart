import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart' show ActionCase;
import 'package:is_docx_module/is_docx_module.dart'
    show backslashEscapingSentence, maxWindowChars;
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart';
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';

import 'docx_releases.dart';
import 'document_place.dart';
import 'expressions.dart';
import 'host_text.dart';
import 'word_document_address.dart';

/// How many characters `read_docx` reads when the model doesn't say:
/// about 5,000 tokens, a few pages of a report.
const readDocxByDefault = 20000;

/// The most characters one `read_docx` call may ask for by default.
const readDocxAtMost = 100000;

/// `read_docx`: one `fetch` of a Word document at [document], by name,
/// keeping only a window of its text, which the web request driver has the
/// reader [reader] names cut. The model gives the name without `.docx`, which
/// the path adds. `maxChars` is [byDefault] unasked and [atMost] at most,
/// both shown in the schema.
///
/// A grant for it reads [document]'s template, [reader] and [atMost] off
/// this, so the two can't drift.
final class ReadDocxTool {
  ReadDocxTool._(
    this.document,
    this.place,
    this.namesFrom,
    this.byDefault,
    this.atMost,
  );

  /// The tool, or null unless 1 <= [byDefault] <= [atMost] <=
  /// [maxWindowChars], the most the reader cuts.
  static ReadDocxTool? of({
    required WordDocumentAddress document,
    required DocumentPlace place,
    NameFindingSentence? namesFrom,
    int byDefault = readDocxByDefault,
    int atMost = readDocxAtMost,
  }) => 1 <= byDefault && byDefault <= atMost && atMost <= maxWindowChars
      ? ReadDocxTool._(document, place, namesFrom, byDefault, atMost)
      : null;

  final WordDocumentAddress document;
  final DocumentPlace place;

  /// The reader the window is cut by: the linked is_docx_module's.
  ProgramRelease get reader => docxToTextRelease;

  final NameFindingSentence? namesFrom;
  final int byDefault;
  final int atMost;

  /// The tool as sent: its name, description, input and proposal.
  late final OneActionTool definition = OneActionTool.of(
    name: ToolName.of('read_docx'),
    description:
        'Reads a Word document ${place.phrase} as text, in light Markdown: '
        'at most maxChars characters from offset, with the '
        "document's length in characters and its fingerprint. To read on, "
        'call again with a later offset. If a later read gives a different '
        'fingerprint, the document has changed since: start again from '
        'offset 0. When you answer from only part of a document, tell '
        'the user how far you read. Give its file name without ".docx": '
        'for "Site report.docx", give "Site report". '
        '${sentenceBefore(namesFrom)}'
        'It keeps headings, lists, tables, footnotes and text boxes. A part '
        'it cannot show as words is marked where it sits, such as a comment, '
        'an equation, a chart, an image or a tracked change. Their content '
        'is not included, and a header or footer is not read, so say so '
        'when an answer might depend on one. $backslashEscapingSentence',
    input: Input.fields3(
      Field(
        const VouchedText.constant(WordDocumentAddress.holeName),
        Schema.string(
          minLength: const VouchedNumber.constant(1),
          maxLength: const VouchedNumber.constant(maxNameLength),
        ),
        description: 'The document\'s file name, without ".docx".',
      ),
      Field.orDefault(
        const VouchedText.constant(_offsetField),
        Schema.integer(minimum: const VouchedNumber.constant(0)),
        0,
        description: 'Where in the text to start, in characters.',
      ),
      Field.orDefault(
        const VouchedText.constant(_maxCharsField),
        Schema.integer(
          minimum: const VouchedNumber.constant(1),
          maximum: hostWrote(atMost),
        ),
        byDefault,
        description: 'The most characters to read.',
      ),
      (String name, int offset, int maxChars) => (),
    ),
    action: ActionName.parse(ActionCase.fetch.wire)!,
    actionInput: record({
      'origin': constant(encodeOrigin(document.origin)),
      'path': record({
        'template': constant(document.template.value),
        'fills': record({
          WordDocumentAddress.holeName: parameter(WordDocumentAddress.hole),
        }),
      }),
      'account': constant(encodeAccount(document.account)),
      'keep': constant(encodeBodyToKeep(BodyToKeep.none)),
      'readAs': _windowCutBy(reader),
    }),
  );
}

/// The longest document name either tool takes, in code points.
const maxNameLength = 250;

/// [bound], which whoever hosts the tool sets, as a bound a refusal may
/// repeat: the model wrote none of it.
VouchedNumber hostWrote(int bound) =>
    VouchedJsonValue.notWrittenBySender(JsonValue.parse(bound))
        .asVouchedInteger();

const _offsetField = 'offset';
final _offset = ParameterName.of(_offsetField);
const _maxCharsField = 'maxChars';
final _maxChars = ParameterName.of(_maxCharsField);

/// A window cut by [reader] from the call's `offset` and `maxChars`, each
/// field but those two spelled by the wire encoder.
Expression _windowCutBy(ProgramRelease reader) {
  final fields =
      JsonObject.parse(
        encodeTextWindow(
          TextWindow.of(offset: 0, maxChars: 1, reader: reader)!,
        ),
      ) ??
      (throw StateError('a window encodes as an object'));
  return record({
    for (final MapEntry(:key, :value) in fields.entries) key: constant(value),
    _offsetField: parameter(_offset),
    _maxCharsField: parameter(_maxChars),
  });
}
