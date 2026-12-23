/// The docx reader, run by the socket unit once per connection, with the
/// connection as standard input and output.
///
/// It reads nothing from a caller that isn't the web request driver: it
/// checks the uid the kernel recorded at `connect()` first, and on any
/// other closes the connection. Otherwise it answers one request with one
/// JSON line and exits, within [answerTimeLimit].
library;

import 'dart:convert';
import 'dart:io';

import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_docx_reader/is_docx_reader.dart';

/// Standard input's file descriptor, which socket activation makes the
/// connection.
const _connection = 0;

Future<void> main() async {
  final caller = AllowedCaller.from(Platform.environment);
  if (caller == null) {
    stderr.writeln('${AllowedCaller.variable} names no user');
    exit(2);
  }
  if (!caller.admits(connectedUserId(_connection))) {
    stderr.writeln('a caller other than ${caller.userId}: closed unread');
    exit(3);
  }
  final answer = await answerOne(stdin).timeout(
    answerTimeLimit,
    onTimeout: () => const DocxRefusalAnswer(DocxRefusalReason.timedOut),
  );
  stdout.add(utf8.encode('${jsonEncode(answer.toJson())}\n'));
  await stdout.flush();
  // Ends the reading isolate too, when the answer is a timeout.
  exit(0);
}
