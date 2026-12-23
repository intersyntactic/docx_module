# Changelog

## 0.3.0

For r4's docx read and write. Breaking:

- `WordDocument.read` throws `DocxRefused`, a `FormatException` carrying a
  `DocxRefusalReason`, and refuses a file past `DocxLimits`: 16 MiB of input,
  2,000 entries, 32 MiB per entry, 64 MiB unzipped in all, 100:1 growth for
  an entry past 1 MiB, XML nested 256 deep, and any document type
  declaration. Pass on the reason, not the message, which can name parts of
  the file.
- `TextWindow` counts characters as Unicode scalar values (runes), not
  UTF-16 units.
- `archive` ^4.7.1, which stops unzipping at the size an entry records.

Added:

- `PlainDocument.parse`, the light Markdown the reader writes, refused with
  a `MarkdownRefusalReason` and a line number for anything else; `render`
  writes it back.
- `writeDocx`, a `.docx` of a `PlainDocument` whose bytes depend on the
  document and `docxWriterVersion` alone, such that
  `WordDocument.read(writeDocx(d)).text == d.render()`.
- `DocxReadRequest` and `DocxReadAnswer`, the wire between the web request
  driver and the docx reader program (`is_docx_reader`, in this repo).

## 0.2.0

Breaking: depends on `checked_json` ^0.7.4, whose `JsonObject` is in this
package's API (`DocumentPart.toJson`, `DocumentPart.fromJson`).

- `toJson` writes its keys sorted, so encoded text changes order.
- `fromJson` refuses what checked_json 0.7.0 refuses: a string holding a
  lone surrogate or a noncharacter, a whole number from 2^53 to 1e21, and
  more than a million values.
- A noncharacter in a .docx (U+FDD0 to U+FDEF, or the last two code points
  of a plane), which XML 1.0 allows and checked_json refuses, reads as
  U+FFFD, written out or as a character reference (`&#xFDD0;`). So every
  part read from a document can be encoded, and so can its text.

## 0.1.0

The first release under this name. It is what `is_documents_module` 0.12.0
was, with `is_document_part_vocabulary` 0.5.0 taken in: `DocumentPartKind`,
`DocumentPartHandle`, `DocumentPart`, `ImageMediaType` and `RecordedTime`
are exported from `package:is_docx_module/is_docx_module.dart`, unchanged.
Both old packages are discontinued in favour of this one.

Reading a Word document is unchanged. A test now fails if `lib` imports
anything but pure `dart:` libraries, `archive`, `checked_json`, `path` and
`xml`.
