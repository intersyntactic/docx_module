# is_docx_tools

The `read_docx` and `write_docx` tools, sent as data. They hold what a Word
document is to a model: each tool's name, description, inputs and bounds,
the reader's window and escaping rule, and the Markdown the writer takes.
The caller supplies only where the documents live.

- **`WordDocumentAddress`**: an origin, a path template whose one hole,
  `name`, comes right before `.docx`, and the account the request goes as.
  A template that could name anything but a Word document is refused.
- **`DocumentPlace`**: the host's phrase for where the documents are, such
  as "in this folder's files", one line.
- **`ReadDocxTool.of(...).definition`**: one `fetch` of `{name}.docx`,
  keeping only a window of its text, cut by the docx reader of the version
  given.
- **`WriteDocxTool(...).definition`**: one PUT of a new `{name}.docx`,
  whose body the web request driver builds from the model's Markdown with
  the writer of the version given. Whether an existing document may be
  replaced is the address's to say. For Microsoft Graph, end the template
  with `?%40microsoft.graph.conflictBehavior=fail`, as the description
  promises.

The grants that let these tools reach a document stay with the caller. A
grant reads the template, the reader or writer version, and `atMost` off
the built tool, so the two can't drift.

The Markdown `write_docx` takes is at most `Text.maxLength` (16,384) code
points: the longest text a tool's expression can hold.
