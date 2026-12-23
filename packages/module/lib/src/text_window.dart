/// Part of a text: the characters from [start] up to [end] of [total].
///
/// A character is a Unicode scalar value (a rune), so a window never splits
/// one, and the counts agree with any other program that counts characters
/// the same way, whatever language it is written in.
final class TextWindow {
  const TextWindow._(this.text, {required this.start, required this.total});

  /// At most [maxChars] characters of [whole] from [offset]. A window that
  /// stops short of the end ends after the last line break in its second
  /// half, when it has one, so a paragraph is not cut mid-sentence. An
  /// [offset] past the end gives an empty window at the end, so a reader
  /// can see where the text stops.
  factory TextWindow.of(
    String whole, {
    required int offset,
    required int maxChars,
  }) {
    final characters = whole.runes.toList();
    final total = characters.length;
    final start = offset.clamp(0, total);
    var end = (start + maxChars).clamp(start, total);
    if (end < total) {
      final lineBreak = characters.lastIndexOf(_lineFeed, end - 1);
      if (lineBreak >= start + maxChars ~/ 2) end = lineBreak + 1;
    }
    return TextWindow._(
      String.fromCharCodes(characters, start, end),
      start: start,
      total: total,
    );
  }

  final String text;

  /// Where [text] starts, in characters.
  final int start;

  /// How many characters the whole text has.
  final int total;

  /// Where [text] ends, in characters.
  int get end => start + text.runes.length;

  /// How many characters come after [end].
  int get left => total - end;
}

const _lineFeed = 0x0A;
