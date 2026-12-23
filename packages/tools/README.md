# is_docx_tools

The `read_docx` and `write_docx` tools, sent as data. They hold what a Word
document is to a model: each tool's name, description, inputs and bounds,
the reader's window and escaping rule, and the Markdown the writer takes.
The caller supplies only where the documents live.

- **`WordDocumentAddress`**: an origin, a path template whose one hole,
  `name`, comes right before the `.docx` that ends a file name (`{name}.docx`
  or `{name}.docx:`), and the account the request goes as. Which paths a
  request may reach is its grant's to say.
- **`DocumentPlace`**: the host's phrase for where the documents are, such
  as "in this folder's files". One line, with no control or format
  characters.
- **`NameFindingSentence`**, optional on both tools: a whole sentence
  telling the model where to find names, such as "Find names with
  list_folder.". It lets the descriptions point at one platform's tool
  without naming it themselves.
- **`ReadDocxTool.of(...).definition`**: one `fetch` of `{name}.docx`,
  keeping only a window of its text, cut by `docxToTextRelease`: the
  linked is_docx_module's reader, at its version.
- **`WriteDocxTool(...).definition`**: one PUT of a new `{name}.docx`,
  whose body the web request driver builds from the model's Markdown with
  `markdownToDocxRelease`, the linked is_docx_module's writer, sent as
  `docxContentType`. Its description promises it never
  replaces a document; the flight rule that grants the write holds that
  promise, refusing a request that could replace one.

The grants that let these tools reach a document stay with the caller. A
grant reads the template, `reader` or `writer` (a `ProgramRelease`), and
`atMost` off the built tool, so the two can't drift.

The Markdown `write_docx` takes is at most `Text.maxLength` (16,384) code
points: the longest text a tool's expression can hold.
