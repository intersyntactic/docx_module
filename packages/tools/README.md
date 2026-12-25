# is_docx_tools

The docx format tools, sent as data: what the docx reader and writer
programs are to a model, and the arguments each run is given. They reach no
network; fetching a document to a file and sending a built file are other
tools', a platform connector's.

- **`WriteDocxTool`**: `write_docx`, a run of `markdown_to_docx` with the
  model's Markdown as standard input and no arguments. The flight rule's
  route keeps its `.docx` as a built file named by its sha256. Its
  Markdown is at most 16,384 code points, the longest text a tool's
  expression holds.
- **`ReadDocxTool`**: `read_docx`, a run of `docx_to_text` on a fetched
  `.docx` named by its sha256, with `--offset 0 --max-chars <windowChars>`:
  the first `windowChars` characters of its text and its length. The host
  sets `windowChars`, which its flight rule's grant must allow. Paging, an
  offset and a size the model chooses, waits on a TEL expression that
  writes a whole number as text.
- **`HostSentence`**: a whole sentence the host adds after what a tool gives
  back, such as "Send it with put_file.", so a tool can point at another
  program's tool without naming it. One line, with no invisible characters.
