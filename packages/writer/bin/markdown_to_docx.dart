/// markdown_to_docx, run by the program driver with the Markdown as
/// standard input. It exits 0 only with a whole `.docx` on standard
/// output. Otherwise it writes nothing there, writes one JSON line on
/// standard error, and exits 1, so a refusal can never be kept as a file.
library;

import 'dart:io';

import 'package:is_docx_writer/is_docx_writer.dart';

Future<void> main() async {
  switch (await writeOne(stdin)) {
    case Written(:final bytes):
      stdout.add(bytes);
      await stdout.flush();
      exit(0);
    case final WriterRefused refused:
      stderr.writeln(refused.toJsonLine());
      await stderr.flush();
      exit(1);
  }
}
