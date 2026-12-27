# Changelog

## 0.6.1

- Takes archive ^4.8.3. Before 4.8.3, the zip decoder unzipped an entry
  marked as a Unix symbolic link whole while it read the directory, before
  any limit here, so a 4.6 MB file holding a deflated "link" of 1 GiB of
  zeros took the reader to over 2 GiB of memory before it was refused.
  4.8.3 refuses a link target over 64 KiB, and `WordDocument.read` turns
  that into `DocxRefused`.
- A test holds `WordDocument.read` to throwing nothing but `DocxRefused`:
  every truncation and thousands of random changes of a stored and a
  deflated `.docx`, an encrypted link entry, and character references to
  numbers that are no character.

## 0.6.0

Breaking: the docx reader's socket wire is gone. The reader is a program
the program driver runs with the file on standard input, so nothing speaks
the socket.

- `DocxReadRequest`, `DocxReadAnswer`, `DocxWindowAnswer` and
  `DocxRefusalAnswer` are removed, with `cutByThisRelease` and
  `DocxWindowAnswer.answers`.
- `maxWindowChars` stays, beside `TextWindow`.

## 0.5.0

For writing a Word document from a model's Markdown in a program that
holds secrets, and naming this package's programs to a release vocabulary.
Breaking:

- `buildDocxFromMarkdown(markdown)` returns a `DocxBuild`: `DocxBuilt` with
  the bytes, or `DocxBuildRefused` with a `MarkdownRefusalReason` and a
  line. It never throws on what the Markdown holds.
- `writeDocx` returns null, rather than throwing a `StateError`, when the
  file would pass `maxWrittenBytes` (16 MiB). Markdown under
  `PlainDocument.maxMarkdownChars` can do that: a megabyte of
  one-character paragraphs is over 16 MiB of XML. The new
  `MarkdownRefusalReason.documentTooLarge` says so.
- `docxModuleVersion` (the package version, tested against the pubspec)
  replaces `docxWriterVersion`. `DocxProgram.markdownToDocx`
  (`is_docx_module.markdown_to_docx`) and `DocxProgram.docxToText`
  (`is_docx_module.docx_to_text`), by their `releaseName`, and
  `docxMediaType` name the writer, the reader and what they make and read,
  as plain strings at the edge, so this package depends on no vocabulary.
- Every `DocxReadAnswer` names the `docxModuleVersion` that cut it, as
  `reader` on the wire beside `window` or `refused`, required when read
  back; `cutByThisRelease` says whether it is the caller's own. A reader
  built on another release can't pass its answers off as this one's.
- `PlainDocument.parse` takes time linear in a line that could pass for a
  link or an image; a megabyte line of `[` took over a minute before.

## 0.4.0

The reader escapes a document's own text, so a stranger's file can't type
one of its markers (`[comment c1 by …]`, `[Also in this document: …]`) or
a heading, list item or table row of its own. Breaking:

- In `PlainDocument.parse` (write_docx's input), a backslash before an
  ASCII punctuation character writes that character, and any other
  backslash is itself: `\[comment c1]` is the words `[comment c1]`, `\#` a
  `#`, `\\` one backslash.
- `WordDocument.read` writes the document's own text escaped by the same
  rule: a `\` before punctuation or a line end as `\\`; a `&` that starts
  a character reference, such as `&#91;`, as `\&`; a `!` just before
  one of its markers, and a `:` or `(` just after one, with a `\` before
  it, so none joins a marker into a link, an image or a note's line;
  every `[` as `\[` (so the only
  bare `[` is one of the reader's own markers, however a forged one is
  spelled), and the first character of a line when it can open a Markdown
  block (one of `` #-*+|><=_~:`[ ``), whatever follows it, with a `\`
  before it; or the `.` or `)` after a number that starts a line. So
  `#hashtag` reads as `\#hashtag`. A paragraph's runs and the reader's
  markers between them are escaped in one pass, so nothing spelled across
  runs or around a marker gets past, and a backslash just before a marker
  is doubled. A line starts after a line feed, carriage return, vertical
  tab, form feed, U+001C to U+001E, U+0085, U+2028 or U+2029, past anything
  `String.trim` takes away and any character that shows nothing: a format
  character (a zero-width space, a word joiner, an invisible tag), anything
  Unicode says may be ignored (a combining grapheme joiner, a variation
  selector, a Hangul filler), or the blank braille pattern. A list item's number text, which the
  file spells, is escaped as the start of its line unless it starts with
  a digit.
  `render` writes the same, so `WordDocument.read(writeDocx(d)).text ==
  d.render()` still holds.
- A comment part's `text` is read as the body is, markers and escaping
  included; its `anchoredText`, and a tracked change's `text`, are as the
  document holds them, with neither.
- In a table row, `\` before any punctuation is read as a pair before the
  row is cut into cells, so `\\|` is a backslash and then a new cell.
- `TextWindow.of` never starts a window between an escaping backslash and
  what it escapes (it starts after the escaped character), and ends one
  character early rather than end there. A window of one character can
  still end on the backslash, so the next one skips the escaped character.
- `DocxWindowAnswer.answers` takes a window that starts at the request's
  offset or one after it, for an offset that parts an escape.
- `**`, `__`, a backtick and `[x](y)` are still refused as formatting in
  `PlainDocument.parse`, escaped or not, and so are U+0085, U+2028 and
  U+2029 with the other control characters, since a block is one line.
- Only an ASCII `[` can start one of the reader's markers. A look-alike
  bracket, such as a fullwidth `［`, is the document's own text and is left
  as it is, since a backslash escapes only ASCII punctuation.
- A heading whose own text ends in ` #` keeps it, though Markdown would
  read it as a closing sequence.
- Two line breaks in a paragraph, then four spaces, read in Markdown as an
  indented code block. The first character after the spaces is still
  escaped, and markers are escaped anywhere, so it forges neither.

Added:

- `backslashEscapingSentence`, the rule in one sentence, for the
  descriptions of tools that hand this text to a model or take Markdown
  from one.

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
