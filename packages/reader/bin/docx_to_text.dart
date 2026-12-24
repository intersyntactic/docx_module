/// docx_to_text, run by the program driver with a fetched `.docx` as
/// standard input and `--offset O --max-chars M` as its only arguments. It
/// exits 0 with one JSON line, a window, on standard output. Otherwise it
/// prints one JSON line, a refusal, on standard error and exits 1.
library;

import 'dart:io';

import 'package:is_docx_reader/is_docx_reader.dart';

Future<void> main(List<String> args) async {
  final run = await readOne(stdin, args);
  final (sink, code) = switch (run) {
    ReaderWindow() => (stdout, 0),
    ReaderRefused() => (stderr, 1),
  };
  sink.writeln(run.toJsonLine());
  await sink.flush();
  // Ends the reading isolate too, after a timeout.
  exit(code);
}
