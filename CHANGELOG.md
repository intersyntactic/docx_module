# Changelog

## 0.2.0

Breaking: depends on `checked_json` ^0.7.0, whose `JsonObject` is in this
package's API (`DocumentPart.toJson`, `DocumentPart.fromJson`).

- `toJson` writes its keys sorted, so encoded text changes order.
- `fromJson` refuses what checked_json 0.7.0 refuses: a string holding a
  lone surrogate or a noncharacter, a whole number from 2^53 to 1e21, and
  more than a million values.
- `toJson` now throws a `JsonFieldException` for a part whose text holds a
  noncharacter (U+FDD0 to U+FDEF, or the last two code points of a plane).
  XML 1.0 allows those, so a .docx can carry one in a comment or tracked
  change. Reading the document is unchanged.

## 0.1.0

The first release under this name. It is what `is_documents_module` 0.12.0
was, with `is_document_part_vocabulary` 0.5.0 taken in: `DocumentPartKind`,
`DocumentPartHandle`, `DocumentPart`, `ImageMediaType` and `RecordedTime`
are exported from `package:is_docx_module/is_docx_module.dart`, unchanged.
Both old packages are discontinued in favour of this one.

Reading a Word document is unchanged. A test now fails if `lib` imports
anything but pure `dart:` libraries, `archive`, `checked_json`, `path` and
`xml`.
