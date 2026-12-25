/// The docx format tools, sent as data: what the docx reader and writer
/// programs are to a model, and the arguments each run is given. They reach
/// no network; fetching and sending files are other tools'.
library;

export 'src/host_text.dart' show HostSentence;
export 'src/read_docx.dart';
export 'src/write_docx.dart';
