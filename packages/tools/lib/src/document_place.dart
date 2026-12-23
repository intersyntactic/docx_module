import 'host_text.dart';

/// Where the documents are, as the phrase the tools' descriptions put after
/// "a Word document", such as "in this folder's files". The host writes it,
/// never the model, and it sits in the middle of a sentence.
final class DocumentPlace {
  const DocumentPlace._(this.phrase);

  /// [phrase] as a place, or null unless it is one line of the host's text
  /// as [isOneLineOfHostText] says, at most [maxLength] long.
  static DocumentPlace? of(String phrase) =>
      isOneLineOfHostText(phrase, maxLength: maxLength)
      ? DocumentPlace._(phrase)
      : null;

  /// The longest phrase, in UTF-16 code units.
  static const maxLength = 120;

  final String phrase;
}

/// A sentence telling the model where to find the documents' names, such
/// as "Find names with list_folder.", put in both tools' descriptions right
/// after how to give a name. The host writes it, never the model.
final class NameFindingSentence {
  const NameFindingSentence._(this.sentence);

  /// [sentence], or null unless it is one line of the host's text as
  /// [isOneLineOfHostText] says, at most [maxLength] long, starting with a
  /// capital letter and ending with a full stop, as an English sentence
  /// does: the descriptions around it are English.
  static NameFindingSentence? of(String sentence) =>
      isOneLineOfHostText(sentence, maxLength: maxLength) &&
          _startsWithCapital.hasMatch(sentence) &&
          sentence.endsWith('.')
      ? NameFindingSentence._(sentence)
      : null;

  /// The longest sentence, in UTF-16 code units.
  static const maxLength = 200;

  final String sentence;
}

final _startsWithCapital = RegExp(r'^\p{Lu}', unicode: true);
