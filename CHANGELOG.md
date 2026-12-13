# Changelog

## 0.1.0

The first release under this name. It is what `is_documents_module` 0.12.0
was, with `is_document_part_vocabulary` 0.5.0 taken in: `DocumentPartKind`,
`DocumentPartHandle`, `DocumentPart`, `ImageMediaType` and `RecordedTime`
are exported from `package:is_docx_module/is_docx_module.dart`, unchanged.
Both old packages are discontinued in favour of this one.

Reading a Word document is unchanged. A test now fails if `lib` imports
anything but pure `dart:` libraries, `archive`, `checked_json`, `path` and
`xml`.
