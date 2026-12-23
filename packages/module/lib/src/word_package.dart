import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:checked_json/checked_json.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import 'docx_refusal.dart';
import 'word_xml.dart';

/// The parts of a `.docx` its words are read from, each relationship found
/// the way Office finds it: through the package's `.rels` parts, not by a
/// fixed name.
typedef WordParts = ({
  XmlElement body,
  XmlDocument? styles,
  XmlDocument? numbering,
  XmlDocument? footnotes,
  XmlDocument? endnotes,
  XmlDocument? comments,
  CommentThreads threads,
  WordPackage package,

  /// The names of the parts the body and notes are read from, whose own
  /// relationships say where their images and charts are.
  String mainName,
  String? footnotesName,
  String? endnotesName,
});

/// The three parts newer Word keeps beside `comments.xml`: which comment
/// replies to which and which are done (`commentsExtended.xml`), each
/// comment's durable id (`commentsIds.xml`), and its time in UTC by that
/// id (`commentsExtensible.xml`).
typedef CommentThreads = ({
  XmlDocument? extended,
  XmlDocument? ids,
  XmlDocument? extensible,
});

/// One relationship of a part: where it points, and whether that is
/// outside the package.
typedef WordRelationship = ({String target, bool external});

/// The `.docx` as an archive, for the parts read only when one document
/// part is asked for: images, charts and the content types.
final class WordPackage {
  WordPackage._(this._archive);

  final _Unzipped _archive;

  late final XmlElement? _contentTypes = _xml(
    _archive,
    '[Content_Types].xml',
  )?.rootElement;

  /// [source]'s relationships by id. A target inside the package is a part
  /// name, resolved against [source]'s folder; one outside is as written.
  Map<String, WordRelationship> relationshipsOf(String source) {
    final folder = p.posix.dirname(source);
    final root = _xml(_archive, _relsOf(source))?.rootElement;
    if (root == null) return const {};
    return {
      for (final relationship in root.childElements)
        if ((
              relationship.getAttribute('Id'),
              relationship.getAttribute('Target'),
            )
            case (final id?, final target?))
          id: relationship.getAttribute('TargetMode') == null
              ? (target: _resolve(folder, target), external: false)
              : (target: target, external: true),
    };
  }

  /// The part [name] as stored, or null when there is none.
  Uint8List? bytes(String name) => _archive.content(name);

  /// The part [name] as text, or null when there is none.
  String? text(String name) => switch (bytes(name)) {
    final content? => _decode(content),
    null => null,
  };

  /// The content type `[Content_Types].xml` gives part [name]: its
  /// override, else the default for its extension.
  String? contentType(String name) {
    final types = _contentTypes;
    if (types == null) return null;
    final partName = '/$name'.toLowerCase();
    final extension = p.posix.extension(name).replaceFirst('.', '');
    String? find(String local, String attribute, String value) => types
        .childElements
        .where(
          (e) =>
              e.name.local == local &&
              e.getAttribute(attribute)?.toLowerCase() == value.toLowerCase(),
        )
        .firstOrNull
        ?.getAttribute('ContentType');
    return find('Override', 'PartName', partName) ??
        find('Default', 'Extension', extension);
  }
}

/// What a relationship points at, read from the last segment of its `Type`,
/// which transitional and strict packages share.
enum _Related {
  officeDocument,
  styles,
  numbering,
  footnotes,
  endnotes,
  comments,
  commentsExtended,
  commentsIds,
  commentsExtensible;

  static _Related? parse(String type) =>
      values.asNameMap()[type.substring(type.lastIndexOf('/') + 1)];
}

const _zipMagic = [0x50, 0x4b, 0x03, 0x04];
const _compoundFileMagic = [0xd0, 0xcf, 0x11, 0xe0];
const _centralDirectoryMagic = [0x50, 0x4b, 0x01, 0x02];

/// Opens [bytes] as a `.docx`, or throws [DocxRefused] saying why it isn't
/// one or is too large or too strange to read.
WordParts openWordParts(List<int> bytes, DocxLimits limits) {
  if (bytes.length > limits.inputBytes) {
    throw DocxRefused(
      DocxRefusalReason.inputTooLarge,
      'more than ${limits.inputBytes} bytes',
    );
  }
  if (_startsWith(bytes, _compoundFileMagic)) {
    throw const DocxRefused(
      DocxRefusalReason.passwordProtectedOrOldDoc,
      'a password-protected document, or an old binary .doc, not a .docx',
    );
  }
  if (!_startsWith(bytes, _zipMagic)) {
    throw const DocxRefused(
      DocxRefusalReason.notWordDocument,
      'not a .docx: not a zip archive',
    );
  }
  // Counted before the archive is decoded, since decoding builds an object
  // for every entry. A signature can also turn up inside stored data, which
  // only ever counts too many.
  if (_occurrences(bytes, _centralDirectoryMagic) > limits.entries) {
    throw DocxRefused(
      DocxRefusalReason.tooManyEntries,
      'more than ${limits.entries} entries',
    );
  }
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } on ArchiveException catch (e) {
    throw DocxRefused(
      DocxRefusalReason.notWordDocument,
      'not a .docx: ${e.message}',
    );
  }
  if (archive.length > limits.entries) {
    throw DocxRefused(
      DocxRefusalReason.tooManyEntries,
      'more than ${limits.entries} entries',
    );
  }
  final unzipped = _Unzipped(archive, limits);

  final main =
      _related(unzipped, '')[_Related.officeDocument] ?? 'word/document.xml';
  final document = _xml(unzipped, main);
  final body = document?.rootElement.wordChild('body');
  if (body == null) {
    throw const DocxRefused(
      DocxRefusalReason.notWordDocument,
      'not a .docx: no document body',
    );
  }
  final related = _related(unzipped, main);
  XmlDocument? part(_Related kind) => switch (related[kind]) {
    final name? => _xml(unzipped, name),
    null => null,
  };
  return (
    body: body,
    styles: part(_Related.styles),
    numbering: part(_Related.numbering),
    footnotes: part(_Related.footnotes),
    endnotes: part(_Related.endnotes),
    comments: part(_Related.comments),
    threads: (
      extended: part(_Related.commentsExtended),
      ids: part(_Related.commentsIds),
      extensible: part(_Related.commentsExtensible),
    ),
    package: WordPackage._(unzipped),
    mainName: main,
    footnotesName: related[_Related.footnotes],
    endnotesName: related[_Related.endnotes],
  );
}

String _relsOf(String source) => p.posix.normalize(
  p.posix.join(
    p.posix.dirname(source),
    '_rels',
    '${p.posix.basename(source)}.rels',
  ),
);

/// [target] as a part name: from the package root when it starts with
/// `/`, else from [folder].
String _resolve(String folder, String target) => target.startsWith('/')
    ? p.posix.normalize(target.substring(1))
    : p.posix.normalize(p.posix.join(folder, target));

bool _startsWith(List<int> bytes, List<int> magic) =>
    bytes.length >= magic.length &&
    [for (var i = 0; i < magic.length; i++) bytes[i] == magic[i]]
        .every((same) => same);

/// The parts [source] relates to, by what each is, from its `.rels` part;
/// `''` is the package itself.
Map<_Related, String> _related(_Unzipped archive, String source) {
  final folder = p.posix.dirname(source);
  final root = _xml(archive, _relsOf(source))?.rootElement;
  if (root == null) return const {};
  final related = <_Related, String>{};
  for (final relationship in root.childElements) {
    final type = relationship.getAttribute('Type');
    final target = relationship.getAttribute('Target');
    if (type == null || target == null) continue;
    if (relationship.getAttribute('TargetMode') != null) continue;
    final kind = _Related.parse(type);
    if (kind == null) continue;
    related.putIfAbsent(kind, () => _resolve(folder, target));
  }
  return related;
}

/// The part [name] parsed, or null when the package has no such part.
XmlDocument? _xml(_Unzipped archive, String name) {
  final content = archive.content(name);
  if (content == null) return null;
  final text = _decode(content);
  try {
    _checkShape(text, name, archive.limits.xmlDepth);
    return XmlDocument.parse(
      text,
      entityMapping: const _InterchangeEntityMapping(),
    );
  } on XmlException catch (e) {
    throw DocxRefused(DocxRefusalReason.notWordDocument, '$name: ${e.message}');
  }
}

/// Refuses [text] when it declares a document type or nests deeper than
/// its limit, read as a stream of events before any tree is built, so
/// neither an entity expansion nor a deep tree is ever made.
void _checkShape(String text, String name, int maxDepth) {
  var depth = 0;
  for (final event in parseEvents(text)) {
    switch (event) {
      case XmlDoctypeEvent():
        throw DocxRefused(
          DocxRefusalReason.hasDocumentType,
          '$name declares a document type',
        );
      case XmlStartElementEvent(isSelfClosing: false):
        if (++depth > maxDepth) {
          throw DocxRefused(
            DocxRefusalReason.xmlTooDeep,
            '$name nests deeper than $maxDepth',
          );
        }
      case XmlEndElementEvent():
        depth--;
      default:
        break;
    }
  }
}

/// [content] as UTF-8 text, without the byte order mark Word may start it
/// with, and with each noncharacter (which XML allows and JSON refuses)
/// replaced by U+FFFD, so every part read from it can be encoded.
String _decode(Uint8List content) {
  final text = utf8.decode(content, allowMalformed: true);
  const byteOrderMark = 0xfeff;
  return replaceNonInterchangeCharacters(
    text.isNotEmpty && text.codeUnitAt(0) == byteOrderMark
        ? text.substring(1)
        : text,
  );
}

/// XML's entities, with a character reference to a noncharacter
/// (`&#xFDD0;`) replaced by U+FFFD as [_decode] replaces one written out.
final class _InterchangeEntityMapping extends XmlDefaultEntityMapping {
  const _InterchangeEntityMapping() : super.xml();

  @override
  String? decodeEntity(String input) => switch (super.decodeEntity(input)) {
    final decoded? => replaceNonInterchangeCharacters(decoded),
    null => null,
  };
}

/// The archive, unzipping each entry once and holding every entry it
/// unzips to the limits in `docx_refusal.dart`.
final class _Unzipped {
  _Unzipped(this._archive, this.limits);

  final Archive _archive;
  final DocxLimits limits;
  final _unzipped = <String, Uint8List>{};
  var _expanded = 0;

  /// The entry [name] unzipped, or null when the package has none. Its size
  /// is checked from the zip's own record of it before a byte is unzipped;
  /// archive stops unzipping at that size, so an entry that understates it
  /// comes out cut short, and is refused as bad XML or read short, never
  /// larger.
  Uint8List? content(String name) {
    if (_unzipped[name] case final done?) return done;
    final file = _archive.findFile(name);
    if (file == null) return null;
    final size = file.size;
    if (size > limits.entryBytes) {
      throw DocxRefused(
        DocxRefusalReason.entryTooLarge,
        '$name unzips to more than ${limits.entryBytes} bytes',
      );
    }
    if (file.rawContent case final ZipFile stored
        when size > limits.ratioFloorBytes &&
            size > limits.ratio * stored.compressedSize) {
      throw DocxRefused(
        DocxRefusalReason.expansionRatioTooHigh,
        '$name unzips to more than ${limits.ratio} times its size',
      );
    }
    _expanded += size;
    if (_expanded > limits.expansionBytes) {
      throw DocxRefused(
        DocxRefusalReason.expansionTooLarge,
        'the parts read unzip to more than ${limits.expansionBytes} bytes',
      );
    }
    final Uint8List content;
    try {
      content = file.content;
    } on ArchiveException catch (e) {
      throw DocxRefused(
        DocxRefusalReason.notWordDocument,
        '$name: ${e.message}',
      );
    }
    if (content.length > size) {
      throw DocxRefused(
        DocxRefusalReason.entryTooLarge,
        '$name unzips to more than it says',
      );
    }
    return _unzipped[name] = content;
  }
}

/// How many times [pattern] occurs in [bytes].
int _occurrences(List<int> bytes, List<int> pattern) {
  var count = 0;
  final first = pattern.first;
  outer:
  for (var i = 0; i <= bytes.length - pattern.length; i++) {
    if (bytes[i] != first) continue;
    for (var j = 1; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) continue outer;
    }
    count++;
  }
  return count;
}
