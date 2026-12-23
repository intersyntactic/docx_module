import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_docx_reader/is_docx_reader.dart';
import 'package:test/test.dart';

List<int> docxOf(String markdown) => writeDocx(PlainDocument.parse(markdown))!;

/// The request line for [file] then [file], in [chunk]-byte pieces, as a
/// socket might deliver them.
Stream<List<int>> sent(
  List<int> file, {
  int offset = 0,
  int maxChars = 1000,
  int? length,
  int chunk = 7,
}) async* {
  final line = utf8.encode(
    '${jsonEncode({'length': length ?? file.length, 'offset': offset, 'maxChars': maxChars})}\n',
  );
  final all = [...line, ...file];
  for (var i = 0; i < all.length; i += chunk) {
    yield all.sublist(i, i + chunk > all.length ? all.length : i + chunk);
  }
}

void main() {
  test('answers a window of the text', () async {
    final answer = await answerOne(
      sent(docxOf('# Title\n\nBody text.'), offset: 2, maxChars: 5),
    );
    expect(answer, isA<DocxWindowAnswer>());
    final window = answer as DocxWindowAnswer;
    expect(
      (window.text, window.start, window.end, window.total),
      ('Title', 2, 7, 19),
    );
  });

  test('an offset past the end gives an empty window at the end', () async {
    final request = DocxReadRequest.of(length: 1, offset: 500, maxChars: 10)!;
    final answer = await answerOne(
      sent(docxOf('Short.'), offset: 500, maxChars: 10),
    ) as DocxWindowAnswer;
    expect((answer.text, answer.start, answer.total), ('', 6, 6));
    expect(answer.answers(request), isTrue);
  });

  test('refuses a file the reader refuses, by reason', () async {
    final zip = ZipEncoder().encode(
      Archive()..add(ArchiveFile.string('a.txt', 'hi')),
    );
    final answer = await answerOne(sent(zip));
    expect(
      answer,
      isA<DocxRefusalAnswer>().having(
        (a) => a.reason,
        'reason',
        DocxRefusalReason.notWordDocument,
      ),
    );
  });

  group('requestInvalid', () {
    Future<void> invalid(Stream<List<int>> input) async => expect(
      await answerOne(input),
      isA<DocxRefusalAnswer>().having(
        (a) => a.reason,
        'reason',
        DocxRefusalReason.requestInvalid,
      ),
    );

    final file = docxOf('x');
    test('fewer bytes than the line says', () {
      return invalid(sent(file, length: file.length + 1));
    });
    test('more bytes than the line says', () {
      return invalid(sent(file, length: file.length - 1));
    });
    test('maxChars over the ceiling', () {
      return invalid(sent(file, maxChars: maxWindowChars + 1));
    });
    test('a negative offset', () => invalid(sent(file, offset: -1)));
    test('a line that is not JSON', () {
      return invalid(Stream.value(utf8.encode('hello\n')));
    });
    test('a line with a field more', () {
      return invalid(
        Stream.value(
          utf8.encode('{"length":1,"offset":0,"maxChars":1,"x":1}\nx'),
        ),
      );
    });
    test('a line longer than 1 KiB with no newline', () {
      return invalid(Stream.value(List.filled(maxRequestLineBytes + 1, 0x20)));
    });
    test('nothing at all', () => invalid(const Stream.empty()));
  });

  test('the answer round-trips as JSON', () {
    const window = DocxWindowAnswer(text: 'a', start: 0, end: 1, total: 1);
    const refusal = DocxRefusalAnswer(DocxRefusalReason.xmlTooDeep);
    for (final answer in [window, refusal]) {
      final back = DocxReadAnswer.fromJson(
        JsonObject.decode(jsonEncode(answer.toJson())),
      );
      expect(jsonEncode(back.toJson()), jsonEncode(answer.toJson()));
    }
  });

  group('AllowedCaller', () {
    test('reads a uid', () {
      expect(
        AllowedCaller.from({AllowedCaller.variable: '1234'})?.user.number,
        1234,
      );
    });
    test('refuses none, root, nobody and the no-user values', () {
      for (final value in [
        null,
        '',
        'x',
        '0',
        '65534',
        '4294967294',
        '4294967295',
        '-5',
      ]) {
        expect(
          AllowedCaller.from({AllowedCaller.variable: ?value}),
          isNull,
          reason: '$value',
        );
      }
    });
    test('admits no descriptor that is not a connected socket', () {
      final caller = AllowedCaller.from({AllowedCaller.variable: '1234'})!;
      expect(caller.refusalAt(-1), contains('not a connected socket'));
      expect(caller.refusalAt(1 << 40), contains('not a connected socket'));
    });
  });
}
