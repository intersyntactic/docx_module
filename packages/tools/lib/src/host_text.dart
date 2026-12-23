/// A whole sentence the host adds to a tool's description, such as "Send
/// the file with put_file.", so a tool can point at another program's tool
/// without naming it itself. The host writes it, never the model.
final class HostSentence {
  const HostSentence._(this.sentence);

  /// [sentence], or null unless it is one line of the host's text as
  /// [isOneLineOfHostText] says, at most [maxLength] long, starting with a
  /// capital letter and ending with a full stop, as an English sentence
  /// does: the descriptions around it are English.
  static HostSentence? of(String sentence) =>
      isOneLineOfHostText(sentence, maxLength: maxLength) &&
          _startsWithCapital.hasMatch(sentence) &&
          sentence.endsWith('.')
      ? HostSentence._(sentence)
      : null;

  /// The longest sentence, in UTF-16 code units.
  static const maxLength = 200;

  final String sentence;
}

final _startsWithCapital = RegExp(r'^\p{Lu}', unicode: true);

/// Whether [text] is something the host may put in a tool's description:
/// not empty, at most [maxLength] UTF-16 code units, no whitespace at
/// either end, and no character that breaks a line, shows nothing or can
/// mean anything: control, format, private-use, unassigned, a lone
/// surrogate, a line or paragraph separator, a default-ignorable character
/// (variation selectors, joiners, fillers) or the blank braille pattern. So
/// it stays one line, and a person reading it sees all the model will.
bool isOneLineOfHostText(String text, {required int maxLength}) =>
    text.isNotEmpty &&
    text.length <= maxLength &&
    text.trim() == text &&
    !_breaksTheLine.hasMatch(text);

final _breaksTheLine = RegExp(
  r'[\p{Cc}\p{Cf}\p{Co}\p{Cn}\p{Cs}\p{Zl}\p{Zp}'
  r'\p{Default_Ignorable_Code_Point}\u2800]',
  unicode: true,
);

/// [sentence] and a space, to go before the next sentence of a
/// description; nothing when there is none.
String sentenceBefore(HostSentence? sentence) =>
    sentence == null ? '' : '${sentence.sentence} ';
