import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';
import 'package:test/test.dart';

import 'support.dart';

WordDocumentAddress? _at(String template) => WordDocumentAddress.of(
  origin: graph,
  template: PathTemplate.parse(template)!,
  account: account,
);

void main() {
  group('WordDocumentAddress', () {
    test('takes a template whose one hole, name, comes right before .docx', () {
      expect(_at('/files/{name}.docx'), isNotNull);
      expect(_at('/files/report-{name}.docx'), isNotNull);
      expect(_at('$folderPath:/{name}.docx:/content'), isNotNull);
      expect(_at('$folderPath:/{name}.docx:/content?a=b'), isNotNull);
    });

    test('refuses one that could name anything but a Word document', () {
      for (final template in [
        '/files/{name}',
        '/files/{name}.docm',
        '/files/{name}.docx.exe',
        '/files/{name}.docxx',
        '/files/{name}.txt',
        '/files/{name}-old.docx',
        '/files/{name}/content.docx',
        '/files/{name}.docx/other.exe',
        '/files/{name}.docx:/other',
        '/files/{name}.docx:/content/more',
        '/files/{name}.docx:',
      ]) {
        expect(_at(template), isNull, reason: template);
      }
    });

    test('refuses a hole of another name, or a second hole', () {
      expect(_at('/files/{file}.docx'), isNull);
      expect(_at('/{folder}/{name}.docx'), isNull);
      expect(_at('/files/report.docx'), isNull);
    });
  });

  group('DocumentPlace', () {
    test('takes one line of the host\'s words', () {
      expect(
        DocumentPlace.of("in this folder's files")?.phrase,
        "in this folder's files",
      );
    });

    test('refuses what would break the sentence it sits in', () {
      for (final phrase in [
        '',
        ' in the folder',
        'in the folder ',
        'in the\nfolder',
        'in the folder',
        'in the\rfolder',
        'x' * (DocumentPlace.maxLength + 1),
        'in the\tfolder',
        'in the\u0000folder',
        'in the \u202Eredlof',
        'in the\u200Bfolder',
        'in the\u0085folder',
      ]) {
        expect(DocumentPlace.of(phrase), isNull, reason: phrase);
      }
    });
  });

  group('NameFindingSentence', () {
    test('takes one whole sentence of the host\'s words', () {
      expect(
        NameFindingSentence.of('Find names with list_folder.')?.sentence,
        'Find names with list_folder.',
      );
      expect(NameFindingSentence.of('Ésta es la lista.'), isNotNull);
    });

    test('refuses what is not one whole sentence on one line', () {
      for (final sentence in [
        '',
        'find names with list_folder.',
        'Find names with list_folder',
        ' Find names.',
        'Find names.\nThen read.',
        'Find\u202E names.',
        '${'X' * NameFindingSentence.maxLength}.',
      ]) {
        expect(NameFindingSentence.of(sentence), isNull, reason: sentence);
      }
    });
  });
}
