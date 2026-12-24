import 'dart:convert';
import 'dart:typed_data';

import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    as program;

/// This program's release: its package and version, which pins
/// is_docx_module exactly, so the two fix all the code that ran.
const writerRelease = (name: 'is_docx_writer', version: '0.1.0');

/// The most bytes of Markdown read from standard input: at most
/// [PlainDocument.maxMarkdownChars] UTF-16 code units, each at most three
/// bytes of UTF-8.
const maxInputBytes = PlainDocument.maxMarkdownChars * 3;

/// What one run came to: a `.docx` to write to standard output, or a
/// refusal to write to standard error.
sealed class WriterRun {
  const WriterRun();
}

/// The `.docx` built.
final class Written extends WriterRun {
  const Written._(this.bytes);

  final Uint8List bytes;
}

/// Why nothing was written: an identifier from a closed set, and the
/// 1-based line it is about, if any. Neither holds text the Markdown's
/// author wrote.
final class WriterRefused extends WriterRun {
  const WriterRefused._(this.identifier, this.line);

  /// Refused as [buildDocxFromMarkdown] refused it.
  WriterRefused._markdown(MarkdownRefusalReason reason, int line)
    : this._(_identifier(reason.name), line > 0 ? line : null);

  /// Refused before the Markdown was parsed.
  WriterRefused._input(WriterInputRefusal reason)
    : this._(_identifier(reason.name), null);

  final program.RefusalIdentifier identifier;
  final int? line;

  /// The one line written to standard error, as the program driver reads
  /// it.
  String toJsonLine() => program.ProgramRefused(
    identifier,
    line: line,
    release: _release,
  ).toProgramLine();
}

/// [name], an enum value's name; every one fits the driver's grammar, as
/// the tests check.
program.RefusalIdentifier _identifier(String name) =>
    program.RefusalIdentifier.parse(name)!;

final _release = program.ProgramRelease.parse(
  writerRelease.name,
  writerRelease.version,
)!;

/// Why standard input was refused before it was read as Markdown.
enum WriterInputRefusal {
  /// Not UTF-8.
  notUtf8,
}

/// Reads all of [input] as UTF-8 Markdown, at most [maxInputBytes], and
/// builds a `.docx` from it. Never throws on what [input] holds.
Future<WriterRun> writeOne(Stream<List<int>> input) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in input) {
    bytes.add(chunk);
    if (bytes.length > maxInputBytes) {
      return WriterRefused._markdown(MarkdownRefusalReason.tooLarge, 0);
    }
  }
  final String markdown;
  try {
    markdown = const Utf8Decoder().convert(bytes.takeBytes());
  } on FormatException {
    return WriterRefused._input(WriterInputRefusal.notUtf8);
  }
  return switch (buildDocxFromMarkdown(markdown)) {
    DocxBuilt(:final bytes) => Written._(bytes),
    DocxBuildRefused(:final reason, :final line) => WriterRefused._markdown(
      reason,
      line,
    ),
  };
}
