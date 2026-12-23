# is_docx_module

intersyntactic's docx module: a Word document (`.docx`) read in pure Dart
as text, and each part its text leaves a hole for read back by its handle.
An agent asked to read the incoming reports is given their words, not their
XML, and can go only as deep into a document as it wants.

It is not a driver. Reading a file is an effect: a tool describes it, the
airlock decides and records it, and the file driver hands back bytes.
Turning those bytes into a document touches nothing, so it is here, in pure
Dart, and starts no process: it runs on every Flutter target
([#1069](https://github.com/enspyrco/intersyntactic/issues/1069),
[#466](https://github.com/enspyrco/intersyntactic/issues/466)).

```dart
import 'package:is_docx_module/is_docx_module.dart';

final report = WordDocument.read(bytes); // throws DocxRefused, saying why
print(report.text);
print(report.part(DocumentPartHandle.parse('c1')!)); // the comment its text calls c1
```

## Types

- `HasText`: a document whose words can be read as one string. Open, not
  sealed, so a format in another package can implement it; a module that
  reads prose accepts `HasText`, not a file format.
- `WordDocument implements HasText`: a `.docx`, read with
  `WordDocument.read(bytes)`. `part(handle)` gives back one part its text
  leaves a hole for, as a `DocumentPart`, or null when the text gave out no
  such handle.

## What a Word document's text is

The document as a person reading it sees it now, in light Markdown:

| In the document | In the text |
| --- | --- |
| A word Word split into several runs | the word, joined |
| A heading (by style name, outline level, or a style it is based on) | `#`, `##`, … |
| A numbered or bulleted paragraph | its label as Word shows it, `3.2`, `(ii)`, `-`, indented by level |
| A heading numbered through its style | `# 3. Findings` |
| A table | `\|` between cells, first row the header |
| A one-column table (a box drawn round paragraphs) | the paragraphs |
| A text box | its paragraphs, once, after the paragraph it sits in |
| A footnote or endnote | `[^1]` where it is referenced, `[^1]: …` after the body, numbered 1, 2, … in the order the body first refers to them; endnotes `[^e1]` |
| A field (page number, date, cross-reference) | the result Word shows |
| A comment | `[comment c1 by Priya Raman]` where its balloon is anchored |
| A tracked insertion not yet accepted | `[inserted i1 by Marcus Bell: approved]` |
| A tracked deletion not yet accepted | `[deleted d1 by Marcus Bell]` |
| An equation | `[equation eq1]` |
| An image, including one in a drawing canvas or group, one in VML, and an embedded object's preview picture | `[image im1: <its alt text>]`, or `[image im1]` with none |
| A chart | `[chart ch1]` |
| Any of those, or a header or footer | one line at the top: `[Also in this document: 1 header, 1 comment, …]` |

A part whose content isn't in the text leaves a hole that names it, so a
reader knows something is there rather than reading past a gap. Each is
numbered by kind in reading order (`c1`, `c2`, `d1`), as a handle for a
tool that reads that part.

A handle is a `DocumentPartHandle`, one case per `DocumentPartKind`: `c`
comment, `i` insertion, `d` deletion, `eq` equation, `im` image, `ch` chart.
It is made only by counting, `DocumentPartHandle.first(kind)` then `.next`,
so one numbered 0 or below can't be built. `DocumentPartHandle.parse` reads
one back from text and returns null for anything that isn't a handle.
`DocumentPartHandle.pattern` is its spelling as a regular expression, for a
tool input schema's `pattern`.

A handle means something only together with the exact bytes it was read
from: it counts in this reader's reading order, so a different file, or the
same file edited, can give `c1` to a different comment.

## One part, by its handle

`part(handle)` reads the part back from the same reading that gave the
text its handles, so `c1` names the same comment in both; nothing counts
twice. What each kind gives:

| Part | What `part` gives |
| --- | --- |
| A comment | author, initials, its words, the text it is anchored to (none for a comment on a point), the time (Word's UTC one when it kept one, else its time with no zone), whether it is done, and the comment it replies to. A reply is a comment of its own, with its own handle |
| A tracked insertion or deletion | author, time, the text put in or taken out |
| An equation | the `m:oMath` element as stored |
| An embedded image | its bytes unconverted, its media type from `[Content_Types].xml`, alt text and title |
| A linked image | where it is, with no bytes |
| A chart | its chart part's XML, which holds the type, title, and the series' cached values |

Null too when the file lacks what the part is made from, such as an image
whose relationship points at no part.

A part is a `DocumentPart`, one case per kind, and each case takes only its
own kind of handle, so a comment carrying `im1` doesn't compile. `toJson`
and `DocumentPart.fromJson` carry one as JSON; the handle says which case
it is. A read is strict: a field missing, extra or of the wrong type is
checked_json's `JsonFieldException`, whose message never repeats what the
sender wrote. A time is a `RecordedTime`: `RecordedTimeUtc` for an instant,
or `RecordedTimeWithoutZone` for Word's `w:date`, a clock time in a zone it
doesn't name.

Left out entirely: hidden text, field instructions, a table of contents (it
only repeats the headings), formatting, and the fallback copy Word stores of
anything new (`mc:AlternateContent`).

The parts are found as Office finds them, through the package's
relationships, not by fixed names. A part that unzips to more than 64 MiB is
refused, so a small file can't unzip into gigabytes.

`WordDocument.read` throws a `FormatException` when the bytes are not a
`.docx`: not a zip, a password-protected document or an old binary `.doc`
(both start the same way), or a zip with no document body.

## Reading a long text in windows

`TextWindow.of(whole, offset:, maxChars:)` is part of a text, so a tool can
hand a model a long document a piece at a time. A window that stops short of
the end is cut after a line break when there is one in its second half. It
counts characters as Unicode scalar values (runes), so it never splits one
and its counts agree with a program in any language. An offset past the end
gives an empty window at the end.

## A stranger's file

`WordDocument.read` refuses, with a `DocxRefused` carrying a
`DocxRefusalReason`, a file past `DocxLimits.standard`: 16 MiB of input,
2,000 entries, 32 MiB unzipped per entry and 64 MiB in all, an entry past
1 MiB that grows more than 100 times, XML nested more than 256 deep, or a
document type declaration (checked on a stream of events before any tree is
built, so no entity is expanded). The reasons are a closed set with no text
from the file in them; the message may name parts of the file and is for a
person, not a model or a log.

The file's own text can't pass for the reader's markers or structure.
Every `[` in it, the first character of a line that can
open a Markdown block (a heading, list item, table row, rule, quote, HTML
or code fence), whatever follows it, and a backslash before punctuation
are each escaped with a backslash, as
`backslashEscapingSentence` says in one sentence for a tool description to
quote: `\[comment c1 by X]`, `\# Heading`, `1\. Item`.

## Writing one

```dart
switch (buildDocxFromMarkdown(markdown)) {
  case DocxBuilt(:final bytes):
    send(bytes);
  case DocxBuildRefused(:final reason, :final line):
    tellTheModel(reason.name, line);
}
```

`buildDocxFromMarkdown` never throws on what the Markdown holds and takes
time linear in it, so a program that holds secrets can call it on what a
stranger steered. It refuses Markdown past `PlainDocument.maxMarkdownChars`
(`tooLarge`), a `.docx` that would pass 16 MiB (`documentTooLarge`), and
anything `PlainDocument.parse` refuses. Underneath,
`WordDocument.read(writeDocx(document)!).text == document.render()`.

`PlainDocument.parse` reads the light Markdown the reader writes, and
nothing else: headings `#` to `######`, one-line paragraphs, ordered and
bulleted lists nested two spaces a level up to nine deep, and tables of two
or more columns with a `| --- |` row after the first. Blocks are a blank
line apart. Anything else is refused with a `MarkdownRefusalReason` and a
line number, so a model that wrote it can fix it: lazy continuation, setext
headings and thematic breaks, code, quotes, HTML, bold, italic, links and
images, two lists in a row (which the reader shows as one), mixed list kinds
at one level, ragged or one-column tables, and text the reader would show as
one of its own markers. Text is escaped as the reader escapes it, so
`\[comment c1]` writes the words `[comment c1]` and `\# x` a paragraph
`# x`.

`writeDocx` writes six stored parts in a fixed order, in a zip it builds
itself, dated 1 January 1980 with no extra fields, so the same document and
`docxModuleVersion` always give the same bytes, on any machine.
`DocxProgram` names the writer and the reader as a release names a program,
beside `docxModuleVersion` and `docxMediaType`.

## The docx reader's wire

`DocxReadRequest` and `DocxReadAnswer` are what the web request driver and
the docx reader program (`is_docx_reader`, in this repo's
`packages/reader`) say over the reader's socket: a JSON line of the request
and then the file's bytes; one JSON line back, a window or a refusal reason.
`DocxWindowAnswer.answers(request)` is the driver's check that a window fits
what it asked for.

The tools that read a SharePoint or OneDrive folder through Microsoft Graph
are in [is_share_point_module](https://github.com/intersyntactic/share_point_module).

## Trying it on a file

```sh
dart run is_docx_module:word_text report.docx
```

## Tests

`dart test` builds small `.docx` files in the test, one per trap, and reads
documents written by pandoc and by macOS's `textutil` as referees. Those two
are never runtime dependencies, and their tests skip where they are not
installed. `dependency_boundary_test.dart` fails if `lib` imports anything
but pure `dart:` libraries, `archive`, `checked_json`, `path` and `xml`.

`docx_writer_test.dart` writes 300 generated documents and checks each reads
back as its `render()` and that every part is strict XML.
