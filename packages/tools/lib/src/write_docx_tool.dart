import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart' show ActionCase;
import 'package:is_docx_module/is_docx_module.dart'
    show ItemList, backslashEscapingSentence;
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    show Expression, ListOf, ParameterName, Text;
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';

import 'document_place.dart';
import 'expressions.dart';
import 'host_text.dart';
import 'read_docx_tool.dart' show maxNameLength;
import 'word_document_address.dart';

/// The most Markdown `write_docx` takes, in code points: the longest text
/// a tool's expression can hold.
const writeDocxMostMarkdown = Text.maxLength;

/// `write_docx`: one PUT of a new Word document to [document], by name,
/// built by the web request driver from the model's Markdown with the
/// writer of [writer]; the Markdown itself is never sent. The model gives
/// the name without `.docx`, which the path adds.
///
/// A grant for it reads [document]'s template and [writer] off this, so
/// the two can't drift.
final class WriteDocxTool {
  WriteDocxTool._(this.document, this.place, this.writer, this.namesFrom);

  /// The tool, or null unless [document]'s template carries the query
  /// option that makes the write fail when the name is taken, which is
  /// what the description promises: Microsoft Graph's
  /// `%40microsoft.graph.conflictBehavior=fail`.
  static WriteDocxTool? of({
    required WordDocumentAddress document,
    required DocumentPlace place,
    required DocxModuleVersion writer,
    NameFindingSentence? namesFrom,
  }) => document.queryOptions.any(failsWhenNameTaken.contains)
      ? WriteDocxTool._(document, place, writer, namesFrom)
      : null;

  final WordDocumentAddress document;
  final DocumentPlace place;
  final DocxModuleVersion writer;
  final NameFindingSentence? namesFrom;

  /// The tool as sent: its name, description, input and proposal.
  late final OneActionTool definition = OneActionTool.of(
    name: ToolName.of('write_docx'),
    description:
        'Writes a new Word document ${place.phrase} from Markdown, named '
        'name plus ".docx". It never replaces a document: if one of that '
        'name is already there, the write fails, so choose another name. '
        '${sentenceBefore(namesFrom)}'
        'Only this light Markdown is written, and anything else is refused '
        'with the line it is on. Blocks are a blank line apart. A heading '
        'is one line of 1 to 6 # and a space. A paragraph is one line. A '
        'list is consecutive lines of items starting "- " or "1. ", each '
        'level indented two spaces more than the one above, at most '
        '${ItemList.maxDepth} levels, with bullets and numbers not mixed at '
        'one level; two lists need a paragraph between them. A table is '
        'consecutive lines of "| a | b |", at least two columns, with a '
        '"| --- | --- |" line after the first. There is no bold, italic, '
        'code, link, image, quote, HTML or horizontal rule, escaped or '
        'not. A reader marker such as [comment c1] or [^1] must be escaped '
        r'as \[comment c1]. '
        '$backslashEscapingSentence',
    input: Input.fields2(
      Field(
        const VouchedText.constant(WordDocumentAddress.holeName),
        Schema.string(
          minLength: const VouchedNumber.constant(1),
          maxLength: const VouchedNumber.constant(maxNameLength),
        ),
        description: 'The new document\'s file name, without ".docx".',
      ),
      Field(
        const VouchedText.constant(_markdownField),
        Schema.string(
          minLength: const VouchedNumber.constant(1),
          maxLength: const VouchedNumber.constant(writeDocxMostMarkdown),
        ),
        description: "The document's text, in the light Markdown above.",
      ),
      (String name, String markdown) => (),
    ),
    action: ActionName.parse(ActionCase.makeWebRequests.wire)!,
    actionInput: ListOf(
      items: [
        record({
          'origin': constant(encodeOrigin(document.origin)),
          'method': constant(encodeMethod(Method.put)),
          'path': record({
            'template': constant(document.template.value),
            'fills': record({
              WordDocumentAddress.holeName: parameter(WordDocumentAddress.hole),
            }),
          }),
          'account': constant(encodeAccount(document.account)),
          'body': _builtBody(writer),
          'keep': constant(encodeBodyToKeep(BodyToKeep.text)),
        }),
      ],
    ),
  );
}

/// A [RequestBody.wordDocument] built by [writer] from the call's
/// `markdown`, each field but the text spelled by the wire encoder.
Expression _builtBody(DocxModuleVersion writer) {
  final encoded = encodeRequestBody(
    RequestBody.wordDocument('', writerVersion: writer)!,
  );
  final fields =
      JsonObject.parse(encoded) ??
      (throw StateError('a request body encodes as an object'));
  return record({
    for (final MapEntry(:key, :value) in fields.entries) key: constant(value),
    _text: parameter(_markdown),
  });
}

/// The field of an encoded [RequestBody] that holds its text.
const _text = 'text';

/// The query option that makes Microsoft Graph refuse a PUT to a name
/// already taken rather than replace what is there, spelled as a path
/// template can hold it.
const failsWhenNameTaken = {'%40microsoft.graph.conflictBehavior=fail'};

const _markdownField = 'markdown';
final _markdown = ParameterName.of(_markdownField);
