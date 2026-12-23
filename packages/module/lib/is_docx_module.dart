/// Word documents (`.docx`) read as text, and each part the text leaves a
/// hole for, by its handle, such as `c1`.
///
/// Reading a file is an effect, decided by the airlock and carried out by
/// the file driver, which hands back bytes. Turning those bytes into a
/// document touches nothing, so it is here, in pure Dart: it starts no
/// process and runs on every Flutter target.
library;

export 'src/body_text_escaping.dart' show backslashEscapingSentence;
export 'src/docx_build.dart';
export 'src/docx_read_wire.dart';
export 'src/docx_refusal.dart';
export 'src/docx_writer.dart';
export 'src/document_part.dart';
export 'src/document_part_handle.dart';
export 'src/has_text.dart';
export 'src/image_media_type.dart';
export 'src/plain_document.dart';
export 'src/program_releases.dart';
export 'src/recorded_time.dart';
export 'src/text_window.dart';
export 'src/word_document.dart';
