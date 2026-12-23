# is_docx_reader

The docx reader: the program that turns a stranger's `.docx` into one window
of its text, away from the web request driver, which holds every account's
credentials.

The socket unit (`Accept=yes`) starts one process per connection, with the
connection as standard input and output: the service must set
`StandardInput=socket` and `StandardOutput=socket`. Under systemd's default
the connection is only fd 3 and fd 0 is `/dev/null`, so every caller is
refused. The process:

1. reads the uid the kernel recorded when the caller connected, and closes
   the connection unread unless it is the one `DOCX_READER_CALLER` names
   (the web request driver's);
2. reads one request: a JSON line `{"length", "offset", "maxChars"}`, then
   exactly `length` bytes, then the end of the stream;
3. answers one JSON line, `{"window": {"text", "start", "end", "total"},
   "reader"}` or `{"refused": "<reason>", "reader"}`, and exits. `reader` is
   the `docxModuleVersion` it was built with, so a driver linking another
   is_docx_module release refuses the answer rather than recording it as
   its own.

A request that is malformed, past `maxChars` 100,000, or whose bytes are
more or fewer than its `length`, is refused as `requestInvalid`. The file is
read with `is_docx_module`'s limits, in a separate isolate, and the whole
answer is held to 10 seconds (`timedOut`); the unit's `RuntimeMaxSec` and
`MemoryMax` are the outer fence. Characters are Unicode scalar values.

```sh
dart compile exe bin/docx_reader.dart -o docx-reader
```
