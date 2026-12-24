import 'dart:isolate';
import 'dart:typed_data';

import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    as program;

/// This program's release: its package and version, which pins
/// is_docx_module exactly, so the two fix all the code that ran.
const readerRelease = (name: 'is_docx_reader', version: '0.3.0');

/// How long reading one file may take, beside whatever limit the runner
/// sets.
const readTimeLimit = Duration(seconds: 10);

/// What one run came to: a window to print on standard output, or a
/// refusal to print on standard error.
sealed class ReaderRun {
  const ReaderRun();

  /// The one line printed.
  String toJsonLine();
}

/// The window cut, as the program driver reads it: the characters from its
/// start up to its end of its total, counted in Unicode code points.
final class ReaderWindow extends ReaderRun {
  const ReaderWindow._(this.window);

  final program.TextWindow window;

  @override
  String toJsonLine() =>
      program.TextWindowRead(window, release: _release).toProgramLine();
}

/// Why there is no window: a [DocxRefusalReason], from a closed set with no
/// text from the file in it.
final class ReaderRefused extends ReaderRun {
  const ReaderRefused._(this.reason);

  final DocxRefusalReason reason;

  @override
  String toJsonLine() => program.ProgramRefused(
    program.RefusalIdentifier.parse(reason.name)!,
    line: null,
    release: _release,
  ).toProgramLine();
}

final _release = program.ProgramRelease.parse(
  readerRelease.name,
  readerRelease.version,
)!;

/// The window [args] ask for: exactly `--offset O` and `--max-chars M`,
/// each once, in either order, with O at least 0 and M from 1 to
/// [maxWindowChars]; null for anything else.
({int offset, int maxChars})? windowAsked(List<String> args) {
  if (args.length != 4) return null;
  final values = <_Flag, int>{};
  for (var i = 0; i < 4; i += 2) {
    final flag = _Flag.parse(args[i]);
    final value = _wholeNumber(args[i + 1]);
    if (flag == null || value == null || values.containsKey(flag)) {
      return null;
    }
    values[flag] = value;
  }
  return switch ((values[_Flag.offset], values[_Flag.maxChars])) {
    (final offset?, final maxChars?)
        when maxChars >= 1 && maxChars <= maxWindowChars =>
      (offset: offset, maxChars: maxChars),
    _ => null,
  };
}

enum _Flag {
  offset('--offset'),
  maxChars('--max-chars');

  const _Flag(this.spelling);

  final String spelling;

  static _Flag? parse(String raw) {
    for (final flag in values) {
      if (flag.spelling == raw) return flag;
    }
    return null;
  }
}

/// [raw] as a whole number from 0, written in plain digits with no sign or
/// leading zero, or null.
int? _wholeNumber(String raw) =>
    _digits.hasMatch(raw) ? int.tryParse(raw) : null;

final _digits = RegExp(r'^(0|[1-9][0-9]{0,8})$');

/// Reads all of [input] as one `.docx`, at most [DocxLimits.inputBytes] of
/// [limits], and cuts the window [args] ask for, reading and cutting within
/// [timeLimit]. The file is read in a separate isolate; the caller ends
/// the process to stop one that runs on. Never throws on what [input] or
/// [args] hold.
Future<ReaderRun> readOne(
  Stream<List<int>> input,
  List<String> args, {
  DocxLimits limits = DocxLimits.standard,
  Duration timeLimit = readTimeLimit,
}) => _readOne(input, args, limits).timeout(
  timeLimit,
  onTimeout: () => const ReaderRefused._(DocxRefusalReason.timedOut),
);

Future<ReaderRun> _readOne(
  Stream<List<int>> input,
  List<String> args,
  DocxLimits limits,
) async {
  final asked = windowAsked(args);
  if (asked == null) {
    return const ReaderRefused._(DocxRefusalReason.requestInvalid);
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in input) {
    bytes.add(chunk);
    if (bytes.length > limits.inputBytes) {
      return const ReaderRefused._(DocxRefusalReason.inputTooLarge);
    }
  }
  final file = bytes.takeBytes();
  return Isolate.run(() => _read(file, asked, limits));
}

/// The window, or a refusal. Anything [WordDocument.read] throws that is
/// not a [DocxRefused] is a file it could not read as a Word document; a
/// window the program driver's type would not take is refused the same way.
ReaderRun _read(
  Uint8List file,
  ({int offset, int maxChars}) asked,
  DocxLimits limits,
) {
  final TextWindow window;
  try {
    final text = WordDocument.read(file, limits: limits).text;
    window = TextWindow.of(
      text,
      offset: asked.offset,
      maxChars: asked.maxChars,
    );
  } on DocxRefused catch (refused) {
    return ReaderRefused._(refused.reason);
  } on Object {
    return const ReaderRefused._(DocxRefusalReason.notWordDocument);
  }
  return switch (program.TextWindow.parse(
    text: window.text,
    start: window.start,
    end: window.end,
    total: window.total,
  )) {
    final parsed? => ReaderWindow._(parsed),
    null => const ReaderRefused._(DocxRefusalReason.notWordDocument),
  };
}
