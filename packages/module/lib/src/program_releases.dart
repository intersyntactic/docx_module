/// This package's programs as another package names a release of one: a
/// [DocxProgram]'s [DocxProgram.releaseName], and [docxModuleVersion]. They
/// are plain strings at the edge so this package depends on no vocabulary;
/// a vocabulary that names releases parses them once.
library;

/// The version every [DocxProgram] is released at: the package's own. A
/// window [DocxProgram.docxToText] gives is this package's code alone; the
/// docx reader program, `is_docx_reader`, adds around it how a request is
/// read and limited, its time limit, and which refusal a failure is.
const docxModuleVersion = '0.5.0';

/// The programs this package's code is.
enum DocxProgram {
  /// `buildDocxFromMarkdown`: Markdown in, a `.docx` out.
  markdownToDocx('is_docx_module.markdown_to_docx'),

  /// `WordDocument.read` cut to a `TextWindow`: a `.docx` in, its text out.
  docxToText('is_docx_module.docx_to_text');

  const DocxProgram(this.releaseName);

  /// The program's name in a release: up to four words of a-z, 0-9 and
  /// `_`, joined by dots.
  final String releaseName;
}

/// The media type of what [DocxProgram.markdownToDocx] makes and
/// [DocxProgram.docxToText] reads.
const docxMediaType =
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
