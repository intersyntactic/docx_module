/// This package's programs as another package names a release of one: a
/// name, and the version every one of them is released at, which is the
/// package's own. They are plain strings so this package depends on no
/// vocabulary; a vocabulary that names releases parses them once.
library;

/// The version of every program here: the package's own, so a version
/// fixes the code that runs, and with it the bytes the writer makes.
const docxModuleVersion = '0.5.0';

/// [buildDocxFromMarkdown](./docx_build.dart): Markdown in, a `.docx` out.
const markdownToDocxProgram = 'is_docx_module.markdown_to_docx';

/// `WordDocument.read` cut to a `TextWindow`: a `.docx` in, its text out.
const docxToTextProgram = 'is_docx_module.docx_to_text';

/// The media type of what [markdownToDocxProgram] makes and
/// [docxToTextProgram] reads.
const docxMediaType =
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
