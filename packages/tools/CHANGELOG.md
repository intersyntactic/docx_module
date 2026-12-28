# Changelog

## 0.3.0

- Breaking: the definitions are is_tool_definition_vocabulary ^0.14.1's
  `OneActionTool`, over is_tool_expression_vocabulary ^0.4.0 and
  is_program_request_vocabulary ^0.9.0. Both tools' JSON is unchanged.

## 0.2.1

- Takes is_docx_module ^0.6.0. The tools' definitions are unchanged.

## 0.2.0

Breaking: the docx format tools only. They reach no network; fetching a
document to a file and sending a built file are a platform connector's
tools.

- `WriteDocxTool().definition`: `write_docx`, a `OneActionTool.run` of the
  `markdown_to_docx` program (is_docx_writer) with the model's Markdown as
  standard input and no arguments.
- `ReadDocxTool.of(windowChars:)`: `read_docx`, a `OneActionTool.run` of
  `docx_to_text` (is_docx_reader) on a fetched file named by the call's
  `sha256`, with `--offset 0 --max-chars <windowChars>`: the first window
  of its text. Paging waits on TEL writing a whole number as text.
- `HostSentence`: a sentence the host adds after what a tool gives back.
- `NameFindingSentence` is now `HostSentence`.
- Removed `ReadDocxTool`, the old `WriteDocxTool`, `WordDocumentAddress`,
  `DocumentPlace`, `docxToTextRelease`, `markdownToDocxRelease`,
  `docxContentType`, `maxNameLength`, `readDocxByDefault` and
  `readDocxAtMost`.
- is_tool_definition_vocabulary ^0.13.2, is_program_request_vocabulary
  ^0.8.1 and is_content_id ^0.2.1; no longer depends on
  is_action_vocabulary, is_account_vocabulary, is_web_address_vocabulary or
  is_web_request_vocabulary.

## 0.1.0

The `read_docx` and `write_docx` tools, sent as data, for any place a
Word document can be reached by name.

- `ReadDocxTool.of(document:, place:, namesFrom:, byDefault:, atMost:)`:
  one `fetch` of `{name}.docx`, keeping a window of its text cut by
  `docxToTextRelease`, the linked is_docx_module's reader.
- `WriteDocxTool(document:, place:, namesFrom:)`: one PUT of a new
  `{name}.docx` whose body the web request driver builds from the model's
  Markdown with `markdownToDocxRelease`, sent as `docxContentType`. The
  Markdown is at most 16,384 code points, the longest text a tool's
  expression holds.
- `WordDocumentAddress.of(origin:, template:, account:)`: a template whose
  one hole, `name`, starts its segment and ends the file name at `.docx`.
- `DocumentPlace` and `NameFindingSentence`: the host's words for where the
  documents are and where to find their names.
- Each tool exposes its template, its reader or writer and its cap, so a
  caller's grant names the same values.
