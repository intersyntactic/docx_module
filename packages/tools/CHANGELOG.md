# Changelog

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
