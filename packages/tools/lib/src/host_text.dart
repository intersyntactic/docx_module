import 'document_place.dart';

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
String sentenceBefore(NameFindingSentence? sentence) =>
    sentence == null ? '' : '${sentence.sentence} ';
