# is_docx_reader

`docx_to_text`: the program that turns a stranger's `.docx` into one window
of its text. The program driver runs it, one process per read, with the
fetched file as standard input. It has no network, opens no file and never
sees a path: the program driver checks the file's sha256 against its name
before the program reads a byte.

```sh
docx_to_text --offset O --max-chars M < file.docx
```

- **Arguments:** exactly `--offset O` and `--max-chars M`, each once, in
  either order. O is a whole number from 0, and M runs from 1 to 100,000.
  Anything else is refused as `requestInvalid`.
- **Input:** read in full, up to `DocxLimits.inputBytes` (16 MiB); more is
  refused as `inputTooLarge`. The file is read with `is_docx_module`'s
  limits in a separate isolate, within 10 seconds (`timedOut`), besides
  whatever time limit the runner's flight rule sets.
- **Exit 0:** one JSON line on standard output,
  `{"window": {"text", "start", "end", "total"}, "release": {"name",
  "version"}}`. Counts are Unicode code points. `start` may be one past the
  offset, where the offset parts an escape from what it escapes.
- **Exit 1:** nothing on standard output, and one JSON line on standard
  error, `{"refused": "<reason>", "release": {…}}`, where the reason is a
  `DocxRefusalReason` name. A refusal holds no text from the file.

`release` is this package and its version. The package pins
`is_docx_module` exactly, so the release fixes all the code that ran, and
infra builds the program from the tag `is_docx_reader-v<version>`.

```sh
dart compile exe bin/docx_to_text.dart -o docx_to_text
```
