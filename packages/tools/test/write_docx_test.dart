import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart';
import 'package:is_docx_module/is_docx_module.dart'
    show
        DocxProgram,
        PlainDocument,
        backslashEscapingSentence,
        docxMediaType,
        docxModuleVersion;
import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';
import 'package:test/test.dart';

import 'support.dart';

final _document = addressAt(
  '$folderPath:/{name}.docx:/content'
  '?%40microsoft.graph.conflictBehavior=fail',
);
final _write = WriteDocxTool(document: _document, place: place);
final _tool = _write.definition;

ProposedRequest _put(Map<String, Object?> input) =>
    switch (proposed(_tool, input)) {
      MakeWebRequestsAction(:final requests) => switch (requests.requests) {
        [final only] => only,
        final many => fail('${many.length} requests'),
      },
      final other => fail('$other'),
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
  group('write_docx proposes', () {
    test('one PUT of {name}.docx at the address, as its account, that '
        'never replaces a document', () {
      final put = _put({'name': 'Site report', 'markdown': 'Hello.'});
      expect(put.method, Method.put);
      expect(put.origin.toString(), 'https://graph.microsoft.com');
      expect(
        put.path.value,
        '/v1.0/drives/b!drive_1/items/01FOLDER:/Site%20report.docx:/content'
        '?%40microsoft.graph.conflictBehavior=fail',
      );
      expect(put.account?.name, 'ens-cam-docx-reader');
      expect(put.keep, BodyToKeep.text);
    });

    test("a body the driver builds from the model's Markdown with the "
        'writer it names, sent as a Word document', () {
      final body = _put({'name': 'a', 'markdown': _everyBlock}).body!;
      expect(body.text, _everyBlock);
      expect(body.contentType, docxContentType);
      expect(body.contentType.value, docxMediaType);
      expect(body.builtBy, markdownToDocxRelease);
    });

    test('characters a name could use to leave the folder are refused, '
        'never sent as structure', () {
      for (final name in hostileNames) {
        expect(
          proposed(_tool, {'name': name, 'markdown': 'x'}),
          allOf(isA<String>(), contains('is not a path segment')),
          reason: name,
        );
      }
    });

    test('no Markdown past what an expression holds', () {
      expect(
        () => _tool.argumentsFor(
          JsonObject.of({
            'name': 'a',
            'markdown': 'x' * (writeDocxMostMarkdown + 1),
          }),
        ),
        throwsA(isA<JsonFieldException>()),
      );
      expect(
        _put({'name': 'a', 'markdown': 'x' * writeDocxMostMarkdown})
            .body!
            .text
            .length,
        writeDocxMostMarkdown,
      );
    });

    test('at most what the driver builds from, even in four-byte '
        'characters', () {
      expect(writeDocxMostMarkdown * 4, lessThan(BuildsBody.largestSource));
    });
  });

  group('write_docx is described', () {
    test("with the docx reader's escaping sentence word for word", () {
      expect(_tool.description, contains(backslashEscapingSentence));
    });

    test('with where the documents are, from the host', () {
      expect(
        _tool.description,
        startsWith("Writes a new Word document in this folder's files"),
      );
    });

    test('with Markdown the writer takes, block for block', () {
      expect(PlainDocument.parse(_everyBlock).blocks, hasLength(7));
    });

    test('with where to find names, when the host gives a sentence', () {
      expect(_tool.description, isNot(contains('list_folder')));
      final hinted = WriteDocxTool(
        document: _document,
        place: place,
        namesFrom: NameFindingSentence.of('Find names with list_folder.'),
      ).definition.description;
      expect(
        hinted,
        contains(
          'so choose another name. Find names with list_folder. Only this',
        ),
      );
    });

    test('as never replacing a document', () {
      expect(_tool.description, contains('It never replaces a document'));
    });
  });

  group('write_docx as a grant reads it', () {
    test('the template and writer it was built with', () {
      expect(
        _write.document.template.value,
        endsWith('?%40microsoft.graph.conflictBehavior=fail'),
      );
      expect(_write.writer, markdownToDocxRelease);
      expect(
        markdownToDocxRelease.name,
        DocxProgram.markdownToDocx.releaseName,
      );
      expect(markdownToDocxRelease.version, docxModuleVersion);
    });
  });

  group('write_docx on the wire', () {
    test('reads back the same, never asking a proposal check, since its '
        'proposal depends on the call', () {
      final parsed = readBack(_tool);
      expect(parsed, isNotNull);
      expect(jsonEncode(parsed!.toJson()), jsonEncode(_tool.toJson()));
    });
  });
}
