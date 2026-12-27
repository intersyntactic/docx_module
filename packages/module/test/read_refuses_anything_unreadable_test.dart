import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

/// A `.docx` built by this package's writer: every part stored.
Uint8List _stored() => switch (buildDocxFromMarkdown(
  '# A heading\n\nSome text, *some emphasis*.\n\n- one\n- two\n\n| a | b |\n|---|---|\n| c | d |',
)) {
  DocxBuilt(:final bytes) => bytes,
  DocxBuildRefused() => throw StateError('the writer refused its own test'),
};

/// A `.docx` with deflated parts, as Word writes one, whose text holds
/// [body].
Uint8List _deflated(String body) {
  final archive = Archive()
    ..add(
      ArchiveFile.bytes(
        '[Content_Types].xml',
        utf8.encode(
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
          'content-types"><Default Extension="xml" '
          'ContentType="application/xml"/></Types>',
        ),
      ),
    )
    ..add(
      ArchiveFile.bytes(
        'word/document.xml',
        utf8.encode(
          '<w:document xmlns:w="$_w"><w:body><w:p><w:r><w:t>$body</w:t>'
          '</w:r></w:p></w:body></w:document>',
        ),
      ),
    );
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

/// Reads [bytes], failing the test on any error but [DocxRefused].
void _readsOrRefuses(Uint8List bytes, String how) {
  try {
    WordDocument.read(bytes).text;
  } on DocxRefused {
    return;
  } on Object catch (error) {
    fail('$how threw ${error.runtimeType}: $error');
  }
}

/// [bytes] with its first entry marked, in the central directory, as a
/// Unix symbolic link, and in its local header as encrypted. The zip
/// decoder reads a link's target while it reads the directory, so the
/// decoder itself throws, before any entry is asked for.
Uint8List _asEncryptedSymbolicLink(Uint8List bytes) {
  final out = Uint8List.fromList(bytes);
  final data = ByteData.sublistView(out);
  for (var at = 0; at + 46 <= out.length; at++) {
    if (data.getUint32(at, Endian.little) == 0x02014b50) {
      out[at + 5] = 3; // made by Unix
      data.setUint16(at + 40, 0xa1ff, Endian.little); // mode: a link, 0777
      final local = data.getUint32(at + 42, Endian.little);
      out[local + 6] |= 1; // encrypted
      return out;
    }
  }
  throw StateError('no central directory entry');
}

/// A readable `.docx` from the writer with one more entry, [size] bytes of
/// zeros deflated, marked as a Unix symbolic link.
Uint8List _withLargeSymbolicLink(int size) {
  final archive = ZipDecoder().decodeBytes(_stored())
    ..add(ArchiveFile.bytes('link', Uint8List(size)));
  final out = Uint8List.fromList(ZipEncoder().encodeBytes(archive));
  final data = ByteData.sublistView(out);
  final name = utf8.encode('link');
  for (var at = 0; at + 46 <= out.length; at++) {
    if (data.getUint32(at, Endian.little) == 0x02014b50 &&
        data.getUint16(at + 28, Endian.little) == name.length &&
        String.fromCharCodes(out, at + 46, at + 46 + name.length) == 'link') {
      out[at + 5] = 3; // made by Unix
      data.setUint16(at + 40, 0xa1ff, Endian.little); // mode: a link, 0777
      return out;
    }
  }
  throw StateError('no link entry');
}

Uint8List _flipped(Uint8List bytes, Random random) {
  final out = Uint8List.fromList(bytes);
  for (var i = 0, n = 1 + random.nextInt(4); i < n; i++) {
    out[random.nextInt(out.length)] = random.nextInt(256);
  }
  return out;
}

void main() {
  group('WordDocument.read throws nothing but DocxRefused', () {
    for (final (name, bytes) in [
      ('a stored .docx', _stored()),
      ('a deflated .docx', _deflated('hello world ' * 50)),
    ]) {
      test('for $name cut short at every length', () {
        for (var n = 0; n < bytes.length; n++) {
          _readsOrRefuses(Uint8List.sublistView(bytes, 0, n), 'length $n');
        }
      });

      test('for $name with bytes changed at random', () {
        final random = Random(42);
        for (var i = 0; i < 4000; i++) {
          _readsOrRefuses(_flipped(bytes, random), 'change $i');
        }
      });
    }

    test('for an encrypted entry marked as a symbolic link', () {
      _readsOrRefuses(_asEncryptedSymbolicLink(_stored()), 'an encrypted link');
    });

    test('refuses a symbolic link larger than the zip decoder follows, '
        'which it would otherwise unzip whole before any limit here', () {
      expect(
        () => WordDocument.read(_withLargeSymbolicLink(1 << 20)),
        throwsA(isA<DocxRefused>()),
      );
    });

    test('for character references to numbers that are no character', () {
      for (final reference in [
        '&#0;',
        '&#1;',
        '&#xD800;',
        '&#xDFFF;',
        '&#xFFFF;',
        '&#x110000;',
        '&#99999999999;',
        '&#xFFFFFFFFFFFFFFFFFFFF;',
        '&#x;',
        '&#-1;',
        '&undeclared;',
      ]) {
        _readsOrRefuses(_deflated('a${reference}b'), reference);
      }
    });
  });
}
