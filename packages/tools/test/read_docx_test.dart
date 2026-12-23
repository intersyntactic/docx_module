import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart';
import 'package:is_docx_module/is_docx_module.dart'
    show
        DocxProgram,
        backslashEscapingSentence,
        docxModuleVersion,
        maxWindowChars;
import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';
import 'package:test/test.dart';

import 'support.dart';

final _document = addressAt('$folderPath:/{name}.docx:/content');
final _read = ReadDocxTool.of(document: _document, place: place)!;
final _tool = _read.definition;

WebFetch _fetch(Map<String, Object?> input) => switch (proposed(_tool, input)) {
  FetchAction(:final fetch) => fetch,
  final other => fail('$other'),
};

void main() {
  group('read_docx proposes', () {
    test('a fetch of {name}.docx at the address, as its account, keeping '
        'only a window of its text', () {
      final fetch = _fetch({'name': 'Site report'});
      expect(fetch.origin.toString(), 'https://graph.microsoft.com');
      expect(
        fetch.path.value,
        '/v1.0/drives/b!drive_1/items/01FOLDER:/Site%20report.docx:/content',
      );
      expect(fetch.account?.name, 'ens-cam-docx-reader');
      expect(fetch.keep, BodyToKeep.none);
      final window = fetch.readAs!;
      expect(
        (window.offset, window.maxChars, window.reader),
        (0, readDocxByDefault, docxToTextRelease),
      );
    });

    test('the offset and maxChars the model asks for', () {
      final window = _fetch({'name': 'a', 'offset': 40000, 'maxChars': 5000})
          .readAs!;
      expect((window.offset, window.maxChars), (40000, 5000));
    });

    test('nothing past maxChars at most', () {
      expect(
        () => _tool.argumentsFor(
          JsonObject.of({'name': 'a', 'maxChars': readDocxAtMost + 1}),
        ),
        throwsA(isA<JsonFieldException>()),
      );
    });

    test('characters a name could use to leave the folder are encoded or '
        'refused, never sent as structure', () {
      for (final (name, segment) in [('50% done', '50%25%20done')]) {
        expect(
          _fetch({'name': name}).path.value,
          endsWith(':/$segment.docx:/content'),
          reason: name,
        );
      }
      for (final name in [...hostileNames, 'a?b', 'a#b']) {
        expect(
          proposed(_tool, {'name': name}),
          allOf(isA<String>(), contains('is not a path segment')),
          reason: name,
        );
      }
    });
  });

  group('read_docx is described', () {
    test("with the docx reader's escaping sentence word for word", () {
      expect(_tool.description, contains(backslashEscapingSentence));
    });

    test('with where the documents are, from the host', () {
      expect(
        _tool.description,
        startsWith("Reads a Word document in this folder's files as text"),
      );
    });

    test('telling the model to start again when the fingerprint changes', () {
      expect(
        _tool.description,
        contains(
          'If a later read gives a different fingerprint, the document has '
          'changed since: start again from offset 0.',
        ),
      );
    });

    test('with where to find names, when the host gives a sentence', () {
      final hinted = ReadDocxTool.of(
        document: _document,
        place: place,
        namesFrom: NameFindingSentence.of('Find names with list_folder.'),
      )!.definition.description;
      expect(
        hinted,
        contains('give "Site report". Find names with list_folder. It keeps'),
      );
      expect(_tool.description, contains('give "Site report". It keeps'));
    });

    test('naming no tool of any one platform', () {
      expect(_tool.description, isNot(contains('list_folder')));
      expect(jsonEncode(_tool.input.schema), isNot(contains('list_folder')));
    });
  });

  group('read_docx as a grant reads it', () {
    test('the template, reader and cap it was built with', () {
      expect(_read.document.template.value, contains('{name}.docx'));
      expect(_read.reader, docxToTextRelease);
      expect(docxToTextRelease.name, DocxProgram.docxToText.releaseName);
      expect(docxToTextRelease.version, docxModuleVersion);
      expect(_read.atMost, readDocxAtMost);
    });
  });

  group('read_docx is made', () {
    test('only with 1 <= byDefault <= atMost <= what the reader cuts', () {
      ReadDocxTool? made(int byDefault, int atMost) => ReadDocxTool.of(
        document: _document,
        place: place,
        byDefault: byDefault,
        atMost: atMost,
      );
      expect(made(1, 1), isNotNull);
      expect(made(maxWindowChars, maxWindowChars), isNotNull);
      expect(made(0, 10), isNull);
      expect(made(11, 10), isNull);
      expect(made(10, maxWindowChars + 1), isNull);
    });
  });

  group('read_docx on the wire', () {
    test('reads back the same, never asking a proposal check, since its '
        'proposal depends on the call', () {
      final parsed = readBack(_tool);
      expect(parsed, isNotNull);
      expect(jsonEncode(parsed!.toJson()), jsonEncode(_tool.toJson()));
    });

    test('proposes the template with its one fill, not a resolved path', () {
      final steps = JsonObject.decode(jsonEncode(_tool.toJson())).raw('steps');
      expect(steps, [
        'propose',
        'fetch',
        {
          'recordOf': {
            'entries': {
              'origin': 'https://graph.microsoft.com',
              'path': {
                'recordOf': {
                  'entries': {
                    'template': '$folderPath:/{name}.docx:/content',
                    'fills': {
                      'recordOf': {
                        'entries': {
                          'name': {
                            'parameterReference': {'parameter': 'name'},
                          },
                        },
                      },
                    },
                  },
                },
              },
              'account': 'ens-cam-docx-reader',
              'keep': 'none',
              'readAs': {
                'recordOf': {
                  'entries': {
                    'offset': {
                      'parameterReference': {'parameter': 'offset'},
                    },
                    'maxChars': {
                      'parameterReference': {'parameter': 'maxChars'},
                    },
                    'reader': {
                      'recordOf': {
                        'entries': {
                          'name': 'is_docx_module.docx_to_text',
                          'version': docxModuleVersion,
                        },
                      },
                    },
                  },
                },
              },
            },
          },
        },
      ]);
    });
  });
}
