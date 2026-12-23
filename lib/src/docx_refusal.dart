/// Why a `.docx`, or a request to read one, was refused. The reasons are a
/// closed set with no text from the file in them, so one can be passed on
/// to a model or a log without carrying a stranger's words.
enum DocxRefusalReason {
  /// Not a zip, or a zip with no Word document body in it.
  notWordDocument,

  /// A password-protected document, or an old binary `.doc`.
  passwordProtectedOrOldDoc,

  /// More than [DocxLimits.inputBytes] of file.
  inputTooLarge,

  /// More than [DocxLimits.entries] entries in the zip.
  tooManyEntries,

  /// One entry unzips to more than [DocxLimits.entryBytes].
  entryTooLarge,

  /// The entries read unzip to more than [DocxLimits.expansionBytes] in all.
  expansionTooLarge,

  /// An entry over [DocxLimits.ratioFloorBytes] unzips to more than
  /// [DocxLimits.ratio] times its stored size.
  expansionRatioTooHigh,

  /// XML nested more than [DocxLimits.xmlDepth] elements deep.
  xmlTooDeep,

  /// XML with a document type declaration, which a `.docx` never needs and
  /// which is how entity expansion gets in.
  hasDocumentType,

  /// Reading took longer than the reader allows.
  timedOut,

  /// The request itself was malformed or over the reader's own limits.
  requestInvalid;

  /// The reason [name] names, or null.
  static DocxRefusalReason? parse(String name) => values.asNameMap()[name];
}

/// How much a `.docx` may hold before it is refused rather than read.
/// [standard] is the reader's; a smaller set is for tests.
final class DocxLimits {
  const DocxLimits({
    this.inputBytes = 16 << 20,
    this.entries = 2000,
    this.entryBytes = 32 << 20,
    this.expansionBytes = 64 << 20,
    this.ratio = 100,
    this.ratioFloorBytes = 1 << 20,
    this.xmlDepth = 256,
  });

  static const standard = DocxLimits();

  /// The most file it may be.
  final int inputBytes;

  /// The most entries its zip may hold.
  final int entries;

  /// The most one entry may unzip to.
  final int entryBytes;

  /// The most all the entries read may unzip to together.
  final int expansionBytes;

  /// The most an entry may grow by when it unzips, once it is past
  /// [ratioFloorBytes]; below that a ratio says nothing, since a few
  /// hundred bytes of repeated XML can pass it.
  final int ratio;
  final int ratioFloorBytes;

  /// The deepest any XML part may nest its elements.
  final int xmlDepth;
}

/// A `.docx` refused for [reason]. [message] may name parts of the file, so
/// it is for a person debugging, never for a model or a log: pass on
/// [reason].
final class DocxRefused extends FormatException {
  const DocxRefused(this.reason, super.message);

  final DocxRefusalReason reason;
}
