# docx_module

The docx module's workspace, resolved into one lock:

- [`packages/module`](packages/module): `is_docx_module`, the library. A
  Word document read as text in pure Dart, refused past fixed limits when it
  comes from a stranger, and written from light Markdown with bytes that
  depend on the document alone. Published to pub.dev.
- [`packages/reader`](packages/reader): `is_docx_reader`, the
  `docx_to_text` program. Not published; infra builds it from its tag,
  `is_docx_reader-v<version>`.
- [`packages/writer`](packages/writer): `is_docx_writer`, the
  `markdown_to_docx` program. Not published; infra builds it from its tag,
  `is_docx_writer-v<version>`.
- [`packages/tools`](packages/tools): `is_docx_tools`, the docx format tools
  as data: `write_docx` now, and `read_docx` once TEL can write a whole
  number as text. Published to pub.dev.

Infra builds a program from its tag with `dart pub get` at the root, then
`dart compile exe packages/<package>/bin/<program>.dart`.

```sh
dart pub get
dart analyze --fatal-infos
(cd packages/module && dart test)
(cd packages/reader && dart test)
(cd packages/writer && dart test)
(cd packages/tools && dart test)
```
