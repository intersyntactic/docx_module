import 'dart:convert';

import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

DocxReadAnswer _readBack(DocxReadAnswer answer) =>
    DocxReadAnswer.fromJson(JsonObject.decode(jsonEncode(answer.toJson())));

void main() {
  group('a DocxReadAnswer', () {
    test('made here names this release as its reader', () {
      const window = DocxWindowAnswer(text: 'a', start: 0, end: 1, total: 1);
      const refusal = DocxRefusalAnswer(DocxRefusalReason.timedOut);
      for (final answer in <DocxReadAnswer>[window, refusal]) {
        expect(answer.reader, docxModuleVersion);
        expect(answer.cutByThisRelease, isTrue);
        expect(answer.toJson().raw('reader'), docxModuleVersion);
      }
    });

    test('reads back the same, reader included', () {
      final window = _readBack(
        const DocxWindowAnswer(text: 'ab', start: 1, end: 3, total: 9),
      );
      expect(window, isA<DocxWindowAnswer>());
      window as DocxWindowAnswer; // cast-ok: checked on the line above
      expect(
        (window.text, window.start, window.end, window.total, window.reader),
        ('ab', 1, 3, 9, docxModuleVersion),
      );
      final refusal = _readBack(
        const DocxRefusalAnswer(DocxRefusalReason.notWordDocument),
      );
      expect(
        (refusal as DocxRefusalAnswer).reason, // cast-ok: a refusal was sent
        DocxRefusalReason.notWordDocument,
      );
    });

    test("from another release is read, and isn't this release's", () {
      final answer = DocxReadAnswer.fromJson(
        JsonObject.decode(
          '{"window": {"text": "a", "start": 0, "end": 1, "total": 1}, '
          '"reader": "0.4.0"}',
        ),
      );
      expect(answer.reader, '0.4.0');
      expect(answer.cutByThisRelease, isFalse);
    });

    test("from another release doesn't answer a request", () {
      final answer = DocxReadAnswer.fromJson(
        JsonObject.decode(
          '{"window": {"text": "a", "start": 0, "end": 1, "total": 1}, '
          '"reader": "0.6.0"}',
        ),
      );
      final request = DocxReadRequest.of(length: 1, offset: 0, maxChars: 1)!;
      expect(
        (answer as DocxWindowAnswer).answers(request),
        isFalse,
      ); // cast-ok: a window was sent
      expect(
        const DocxWindowAnswer(
          text: 'a',
          start: 0,
          end: 1,
          total: 1,
        ).answers(request),
        isTrue,
      );
    });

    test('whose reader is not a version is refused', () {
      for (final reader in ['', 'x', '0.5', '00.5.0', '0.5.0-beta', ' 0.5.0']) {
        expect(
          () => DocxReadAnswer.fromJson(
            JsonObject.decode('{"refused": "timedOut", "reader": "$reader"}'),
          ),
          throwsFormatException,
          reason: reader,
        );
      }
    });

    test('that names no reader is refused, as an older reader writes it', () {
      for (final line in [
        '{"window": {"text": "a", "start": 0, "end": 1, "total": 1}}',
        '{"refused": "timedOut"}',
      ]) {
        expect(
          () => DocxReadAnswer.fromJson(JsonObject.decode(line)),
          throwsFormatException,
          reason: line,
        );
      }
    });
  });
}
