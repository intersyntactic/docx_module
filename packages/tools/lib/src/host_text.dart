import 'document_place.dart';

/// Whether [text] is something the host may put in a tool's description:
/// not empty, at most [maxLength] UTF-16 code units, no whitespace at
/// either end, and no control, format, line or paragraph separator
/// character, so it stays one line and reads in the order written.
bool isOneLineOfHostText(String text, {required int maxLength}) =>
    text.isNotEmpty &&
    text.length <= maxLength &&
    text.trim() == text &&
    !_breaksTheLine.hasMatch(text);

final _breaksTheLine = RegExp(r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]', unicode: true);

/// [sentence] and a space, to go before the next sentence of a
/// description; nothing when there is none.
String sentenceBefore(NameFindingSentence? sentence) =>
    sentence == null ? '' : '${sentence.sentence} ';
