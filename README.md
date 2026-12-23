# docx_module

The docx module's workspace, resolved into one lock:

- [`packages/module`](packages/module): `is_docx_module`, the library. A
  Word document read as text in pure Dart, refused past fixed limits when it
  comes from a stranger, and written from light Markdown with bytes that
  depend on the document alone. Published to pub.dev.
- [`packages/reader`](packages/reader): `is_docx_reader`, the docx reader
  program. Not published; infra builds it from its tag,
  `is_docx_reader-v<version>`.

```sh
dart pub get
dart analyze --fatal-infos
(cd packages/module && dart test)
(cd packages/reader && dart test)
```
