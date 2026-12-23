import 'package:is_docx_module/is_docx_module.dart'
    show DocxProgram, docxMediaType, docxModuleVersion;
import 'package:is_web_request_vocabulary/is_web_request_vocabulary.dart';

/// The reader `read_docx` names: the linked is_docx_module's
/// [DocxProgram.docxToText], at its version. A grant for the tool names
/// the same release.
final docxToTextRelease = _release(DocxProgram.docxToText);

/// The builder `write_docx` names: the linked is_docx_module's
/// [DocxProgram.markdownToDocx], at its version. A grant for the tool names
/// the same release.
final markdownToDocxRelease = _release(DocxProgram.markdownToDocx);

/// What [markdownToDocxRelease] makes, as the body's content type.
final docxContentType =
    ContentType.parse(docxMediaType) ??
    (throw StateError('$docxMediaType is a media type'));

ProgramRelease _release(DocxProgram program) =>
    ProgramRelease.parse(
      name: program.releaseName,
      version: docxModuleVersion,
    ) ??
    (throw StateError(
      '${program.releaseName} $docxModuleVersion is a release',
    ));
