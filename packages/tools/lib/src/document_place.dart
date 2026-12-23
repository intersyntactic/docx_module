/// Where the documents are, as the phrase the tools' descriptions put after
/// "a Word document", such as "in this folder's files". The host writes it,
/// never the model, and it sits in the middle of a sentence.
final class DocumentPlace {
  const DocumentPlace._(this.phrase);

  /// [phrase] as a place, or null when it is empty, longer than
  /// [maxLength], starts or ends with whitespace, or breaks a line.
  static DocumentPlace? of(String phrase) =>
      phrase.isNotEmpty &&
          phrase.length <= maxLength &&
          phrase.trim() == phrase &&
          !_lineBreak.hasMatch(phrase)
      ? DocumentPlace._(phrase)
      : null;

  /// The longest phrase, in UTF-16 code units.
  static const maxLength = 120;

  final String phrase;
}

final _lineBreak = RegExp('[\n\v\f\r\x1C-\x1E\x85  ]');
