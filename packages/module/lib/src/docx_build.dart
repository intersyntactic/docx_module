import 'dart:typed_data';

import 'docx_writer.dart';
import 'plain_document.dart';

/// What [buildDocxFromMarkdown] came to: the file's bytes, or why there
/// are none.
sealed class DocxBuild {
  const DocxBuild();
}

/// The `.docx` built, at most [maxWrittenBytes].
final class DocxBuilt extends DocxBuild {
  const DocxBuilt._(this.bytes);

  final Uint8List bytes;
}

/// The Markdown was refused for [reason] at 1-based [line] (0 when it is
/// the whole text). Neither holds text the Markdown's author wrote, so
/// both may go back to the model that wrote it.
final class DocxBuildRefused extends DocxBuild {
  const DocxBuildRefused._(this.reason, this.line);

  final MarkdownRefusalReason reason;
  final int line;
}

/// [markdown] parsed as a [PlainDocument] and written as a `.docx`, or
/// refused: with [MarkdownRefusalReason.tooLarge] past
/// [PlainDocument.maxMarkdownChars], with
/// [MarkdownRefusalReason.documentTooLarge] when the file would be past
/// [maxWrittenBytes], and otherwise as [PlainDocument.parse] refuses it.
/// It never throws on what [markdown] holds, and its time is linear in its
/// length, so a program that sends what a stranger steered can call it
/// with nothing around it.
DocxBuild buildDocxFromMarkdown(String markdown) {
  final PlainDocument document;
  try {
    document = PlainDocument.parse(markdown);
  } on MarkdownRefused catch (refused) {
    return DocxBuildRefused._(refused.reason, refused.line);
  }
  return switch (writeDocx(document)) {
    final bytes? => DocxBuilt._(bytes),
    null => const DocxBuildRefused._(MarkdownRefusalReason.documentTooLarge, 0),
  };
}
