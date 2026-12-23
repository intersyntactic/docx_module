# is_docx_writer

`markdown_to_docx`: the program that writes a `.docx` from a model's light
Markdown. The program driver runs it, one process per write, with the
Markdown as standard input, and keeps what it prints, hashed, as a built
file. It has no network, opens no file and never sees a path.

```sh
markdown_to_docx < document.md > document.docx
```

- **Input:** UTF-8 Markdown, at most three bytes for each UTF-16 unit
  `PlainDocument.maxMarkdownChars` allows; more is refused as `tooLarge`,
  and anything that isn't UTF-8 as `notUtf8`. Otherwise it is read as
  `buildDocxFromMarkdown` reads it.
- **Exit 0:** a whole `.docx` on standard output, and nothing else
  anywhere.
- **Exit 1:** nothing on standard output, and one JSON line on standard
  error, `{"refused": "<reason>", "line"?: N, "release": {"name",
  "version"}}`. The reason is a `MarkdownRefusalReason` name or `notUtf8`,
  and the line is the Markdown line it is about. A refusal can never be
  kept as a file.

`release` is this package and its version. The package pins
`is_docx_module` exactly, so the release fixes every byte it writes, and
infra builds the program from the tag `is_docx_writer-v<version>`.

```sh
dart compile exe bin/markdown_to_docx.dart -o markdown_to_docx
```
