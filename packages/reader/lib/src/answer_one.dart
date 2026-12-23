import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';

/// The longest request line read before the bytes.
const maxRequestLineBytes = 1024;

/// How long one answer may take, reading the request included.
const answerTimeLimit = Duration(seconds: 10);

/// Reads one request from [input] (a JSON line, then exactly its `length`
/// bytes of file, then the end of the stream) and answers it: a window of
/// the file's text, or why not.
///
/// The file is read in a separate isolate, so the caller's own timer can
/// still fire while it runs; the caller ends the process to stop it.
Future<DocxReadAnswer> answerOne(
  Stream<List<int>> input, {
  DocxLimits limits = DocxLimits.standard,
}) async {
  final request = await _readRequest(input, limits);
  return switch (request) {
    (final request?, final bytes?) => Isolate.run(
      () => _window(bytes, request, limits),
    ),
    _ => const DocxRefusalAnswer(DocxRefusalReason.requestInvalid),
  };
}

DocxReadAnswer _window(
  Uint8List bytes,
  DocxReadRequest request,
  DocxLimits limits,
) {
  try {
    final text = WordDocument.read(bytes, limits: limits).text;
    return DocxWindowAnswer.of(
      TextWindow.of(text, offset: request.offset, maxChars: request.maxChars),
    );
  } on DocxRefused catch (e) {
    return DocxRefusalAnswer(e.reason);
  } on FormatException {
    return const DocxRefusalAnswer(DocxRefusalReason.notWordDocument);
  }
}

/// The request and its bytes, or nulls when the line is too long, not a
/// request, or the bytes that follow are more or fewer than it says.
Future<(DocxReadRequest?, Uint8List?)> _readRequest(
  Stream<List<int>> input,
  DocxLimits limits,
) async {
  final line = BytesBuilder(copy: false);
  final body = BytesBuilder(copy: false);
  DocxReadRequest? request;
  await for (final chunk in input) {
    var rest = chunk;
    if (request == null) {
      final newline = chunk.indexOf(_newline);
      if (newline == -1) {
        line.add(chunk);
        if (line.length > maxRequestLineBytes) return (null, null);
        continue;
      }
      line.add(chunk.sublist(0, newline));
      if (line.length > maxRequestLineBytes) return (null, null);
      request = _parse(line.takeBytes(), limits);
      if (request == null) return (null, null);
      rest = chunk.sublist(newline + 1);
    }
    body.add(rest);
    if (body.length > request.length) return (null, null);
  }
  if (request == null || body.length != request.length) return (null, null);
  return (request, body.takeBytes());
}

DocxReadRequest? _parse(List<int> line, DocxLimits limits) {
  try {
    final request = DocxReadRequest.fromJson(
      JsonObject.decode(const Utf8Decoder().convert(line)),
    );
    return request.length <= limits.inputBytes ? request : null;
  } on FormatException {
    return null;
  }
}

const _newline = 0x0A;
