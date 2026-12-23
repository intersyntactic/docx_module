import 'package:checked_json/checked_json.dart';

import 'docx_refusal.dart';
import 'text_window.dart';

/// The most characters one window may ask for. The reader refuses more with
/// [DocxRefusalReason.requestInvalid], whatever the caller's own limit.
const maxWindowChars = 100000;

/// What the web request driver asks the docx reader over its socket: a JSON
/// line of this, then exactly [length] bytes of the file.
///
/// Characters are Unicode scalar values (runes), as [TextWindow] counts
/// them.
final class DocxReadRequest {
  const DocxReadRequest._({
    required this.length,
    required this.offset,
    required this.maxChars,
  });

  /// A request, or null when [length] is not 1 to [DocxLimits.inputBytes]
  /// of [limits], [offset] is negative, or [maxChars] is not 1 to
  /// [maxWindowChars].
  static DocxReadRequest? of({
    required int length,
    required int offset,
    required int maxChars,
    DocxLimits limits = DocxLimits.standard,
  }) =>
      length >= 1 &&
          length <= limits.inputBytes &&
          offset >= 0 &&
          maxChars >= 1 &&
          maxChars <= maxWindowChars
      ? DocxReadRequest._(length: length, offset: offset, maxChars: maxChars)
      : null;

  /// How many bytes of file follow the line.
  final int length;

  /// The first character wanted.
  final int offset;

  /// The most characters wanted.
  final int maxChars;

  /// [json] as a request, or a [FormatException]: a field missing or of the
  /// wrong type, a field more, or values [DocxReadRequest.of] refuses.
  factory DocxReadRequest.fromJson(JsonObject json) => json.strictly(
    (r) =>
        of(
          length: r.integer('length'),
          offset: r.integer('offset'),
          maxChars: r.integer('maxChars'),
        ) ??
        (throw const FormatException('a request out of range')),
  );

  JsonObject toJson() =>
      JsonObject.of({'length': length, 'offset': offset, 'maxChars': maxChars});
}

/// What the docx reader answers: one line of JSON, then it closes.
sealed class DocxReadAnswer {
  const DocxReadAnswer();

  /// [json] as an answer, or a [FormatException]. The driver checks a
  /// window against its request besides: see [DocxWindowAnswer.answers].
  factory DocxReadAnswer.fromJson(JsonObject json) => json.strictly(
    (r) => r.has('window')
        ? r.decoded('window', DocxWindowAnswer._fromJson)
        : DocxRefusalAnswer(
            r.parsed(
              'refused',
              DocxRefusalReason.parse,
              const WantedPhrase('a refusal reason'),
            ),
          ),
  );

  JsonObject toJson();
}

/// The text from [start] up to [end] of [total] characters.
final class DocxWindowAnswer extends DocxReadAnswer {
  const DocxWindowAnswer({
    required this.text,
    required this.start,
    required this.end,
    required this.total,
  });

  /// [window] as an answer.
  DocxWindowAnswer.of(TextWindow window)
    : this(
        text: window.text,
        start: window.start,
        end: window.end,
        total: window.total,
      );

  final String text;
  final int start;
  final int end;
  final int total;

  /// Whether this is a window [request] could have been answered with:
  /// starting at its offset (or at [total], when the offset is past it), or
  /// one after it, which the reader gives when the offset parts an escape
  /// from what it escapes (this check can't tell that case from another),
  /// ending where its text ends, no longer than it asked for, and inside
  /// the text.
  bool answers(DocxReadRequest request) {
    final characters = text.runes.length;
    final asked = request.offset < total ? request.offset : total;
    return (start == asked || start == asked + 1) &&
        end == start + characters &&
        characters <= request.maxChars &&
        end <= total;
  }

  static DocxWindowAnswer _fromJson(JsonObject json) => json.strictly(
    (r) => DocxWindowAnswer(
      text: r.string('text'),
      start: r.integer('start'),
      end: r.integer('end'),
      total: r.integer('total'),
    ),
  );

  @override
  JsonObject toJson() => JsonObject.of({
    'window': {'text': text, 'start': start, 'end': end, 'total': total},
  });
}

/// The reader would not read the file, or the request, for [reason].
final class DocxRefusalAnswer extends DocxReadAnswer {
  const DocxRefusalAnswer(this.reason);

  final DocxRefusalReason reason;

  @override
  JsonObject toJson() => JsonObject.of({'refused': reason.name});
}
