/// The read_docx and write_docx tools, sent as data: what a Word document
/// is to a model. The caller supplies only where the documents live, and
/// keeps the grants that let the tools reach them.
library;

export 'src/docx_releases.dart';
export 'src/document_place.dart';
export 'src/read_docx_tool.dart'
    show ReadDocxTool, maxNameLength, readDocxAtMost, readDocxByDefault;
export 'src/word_document_address.dart';
export 'src/write_docx_tool.dart';
