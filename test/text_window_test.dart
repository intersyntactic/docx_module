import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

void main() {
  test('counts characters, not UTF-16 units', () {
    // Each emoji is two UTF-16 units and one character.
    final w = TextWindow.of(
      '\u{1F600}\u{1F601}\u{1F602}',
      offset: 1,
      maxChars: 1,
    );
    expect(w.text, '\u{1F601}');
    expect((w.start, w.end, w.total, w.left), (1, 2, 3, 1));
  });

  test('never holds more than maxChars', () {
    final w = TextWindow.of('\u{1F600}' * 10, offset: 3, maxChars: 4);
    expect(w.text.runes.length, 4);
    expect(w.start, 3);
  });

  test('ends after a line break in its second half', () {
    final w = TextWindow.of('abcdef\nghij', offset: 0, maxChars: 9);
    expect(w.text, 'abcdef\n');
    expect(w.end, 7);
  });

  test('ignores a line break in its first half', () {
    final w = TextWindow.of('ab\ncdefghij', offset: 0, maxChars: 8);
    expect(w.text, 'ab\ncdefg');
  });

  test('an offset past the end gives an empty window at the end', () {
    final w = TextWindow.of('abc', offset: 10, maxChars: 5);
    expect((w.text, w.start, w.end, w.total), ('', 3, 3, 3));
  });

  test('windows laid end to end give back the whole text', () {
    final whole = 'One \u{1F600}\ntwo three\nfour\u{1F601} five\n' * 7;
    final pieces = StringBuffer();
    var offset = 0;
    while (true) {
      final w = TextWindow.of(whole, offset: offset, maxChars: 11);
      if (w.text.isEmpty) break;
      expect(w.start, offset);
      pieces.write(w.text);
      offset = w.end;
    }
    expect(pieces.toString(), whole);
  });
}
