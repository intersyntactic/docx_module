import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;

import 'plain_document.dart';

/// The version of the writer, which with the document fixes the bytes:
/// the same [PlainDocument] and the same version always give the same file.
/// It moves with the package version.
const docxWriterVersion = '0.3.0';

/// The most a written `.docx` may be.
const maxWrittenBytes = 16 << 20;

/// [document] written as a `.docx`: the same document always gives the
/// same bytes. Every part is stored, not compressed, in a fixed order, with
/// a fixed date and no random ids, so the bytes depend on this code alone.
///
/// A [StateError] if the file would be more than [maxWrittenBytes], which a
/// document parsed from at most [PlainDocument.maxMarkdownChars] of
/// Markdown can't reach.
Uint8List writeDocx(PlainDocument document) {
  final lists = <ItemList>[
    for (final block in document.blocks)
      if (block is ItemList) block,
  ];
  final listIds = {for (final (i, list) in lists.indexed) list: i + 1};
  final body = StringBuffer();
  for (final block in document.blocks) {
    switch (block) {
      case Heading(:final level, :final text):
        body.write(
          '<w:p><w:pPr><w:pStyle w:val="Heading$level"/>'
          '<w:outlineLvl w:val="${level - 1}"/></w:pPr>${_runs(text)}</w:p>',
        );
      case Paragraph(:final text):
        body.write('<w:p>${_runs(text)}</w:p>');
      case final ItemList list:
        _list(body, list, listIds[list]!, 0);
      case Table(:final rows, :final width):
        _table(body, rows, width);
    }
  }
  final parts = <(String, String)>[
    ('[Content_Types].xml', _contentTypes),
    ('_rels/.rels', _packageRelationships),
    (
      'word/document.xml',
      '$_xmlDeclaration<w:document xmlns:w="$_w">'
          '<w:body>$body<w:sectPr/></w:body></w:document>',
    ),
    ('word/_rels/document.xml.rels', _documentRelationships),
    ('word/styles.xml', _styles),
    ('word/numbering.xml', _numbering(lists)),
  ];
  final bytes = _storedZip([
    for (final (name, xml) in parts) (name, utf8.encode(xml)),
  ]);
  if (bytes.length > maxWrittenBytes) {
    throw StateError('a .docx of more than $maxWrittenBytes bytes');
  }
  return bytes;
}

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _xmlDeclaration =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

/// [text] as runs: a tab is Word's own tab element, everything else a text
/// element that keeps its spaces.
String _runs(String text) => [
  for (final (i, piece) in text.split('\t').indexed) ...[
    if (i > 0) '<w:r><w:tab/></w:r>',
    if (piece.isNotEmpty)
      '<w:r><w:t xml:space="preserve">${_escaped(piece)}</w:t></w:r>',
  ],
].join();

String _escaped(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

void _list(StringBuffer body, ItemList list, int id, int depth) {
  for (final item in list.items) {
    body.write(
      '<w:p><w:pPr><w:pStyle w:val="ListParagraph"/><w:numPr>'
      '<w:ilvl w:val="$depth"/><w:numId w:val="$id"/></w:numPr></w:pPr>'
      '${_runs(item.text)}</w:p>',
    );
    if (item.nested case final nested?) _list(body, nested, id, depth + 1);
  }
}

void _table(StringBuffer body, List<List<String>> rows, int width) {
  body.write(
    '<w:tbl><w:tblPr><w:tblStyle w:val="TableGrid"/>'
    '<w:tblW w:w="0" w:type="auto"/></w:tblPr><w:tblGrid>'
    '${'<w:gridCol/>' * width}</w:tblGrid>',
  );
  for (final (i, row) in rows.indexed) {
    body.write('<w:tr>');
    if (i == 0) body.write('<w:trPr><w:tblHeader/></w:trPr>');
    for (final cell in row) {
      body.write('<w:tc><w:p>${_runs(cell)}</w:p></w:tc>');
    }
    body.write('</w:tr>');
  }
  // Word joins two tables with nothing between them into one.
  body.write('</w:tbl><w:p/>');
}

/// One numbering definition and one instance per list, so each list
/// numbers from 1, with each level's kind as the list has it.
String _numbering(List<ItemList> lists) {
  final out = StringBuffer('$_xmlDeclaration<w:numbering xmlns:w="$_w">');
  for (final (i, list) in lists.indexed) {
    out.write('<w:abstractNum w:abstractNumId="$i">');
    for (final (level, kind) in list.kinds.indexed) {
      final (format, text) = switch (kind) {
        ListKind.ordered => ('decimal', '%${level + 1}.'),
        ListKind.bulleted => ('bullet', '•'),
      };
      out.write(
        '<w:lvl w:ilvl="$level"><w:start w:val="1"/>'
        '<w:numFmt w:val="$format"/><w:lvlText w:val="$text"/>'
        '<w:lvlJc w:val="left"/><w:pPr><w:ind w:left="${720 * (level + 1)}" '
        'w:hanging="360"/></w:pPr></w:lvl>',
      );
    }
    out.write('</w:abstractNum>');
  }
  for (var i = 0; i < lists.length; i++) {
    out.write(
      '<w:num w:numId="${i + 1}"><w:abstractNumId w:val="$i"/></w:num>',
    );
  }
  out.write('</w:numbering>');
  return out.toString();
}

final _styles =
    '$_xmlDeclaration<w:styles xmlns:w="$_w">'
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal">'
    '<w:name w:val="Normal"/></w:style>'
    '${[for (var level = 1; level <= 6; level++) '<w:style w:type="paragraph" w:styleId="Heading$level">'
          '<w:name w:val="heading $level"/><w:basedOn w:val="Normal"/>'
          '<w:next w:val="Normal"/><w:qFormat/>'
          '<w:pPr><w:keepNext/><w:outlineLvl w:val="${level - 1}"/></w:pPr>'
          '<w:rPr><w:b/><w:sz w:val="${36 - 4 * level}"/></w:rPr></w:style>'].join()}'
    '<w:style w:type="paragraph" w:styleId="ListParagraph">'
    '<w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/>'
    '<w:pPr><w:ind w:left="720"/></w:pPr></w:style>'
    '<w:style w:type="table" w:styleId="TableGrid">'
    '<w:name w:val="Table Grid"/><w:tblPr><w:tblBorders>'
    '${['top', 'left', 'bottom', 'right', 'insideH', 'insideV'].map((side) => '<w:$side w:val="single" w:sz="4" w:space="0" w:color="auto"/>').join()}'
    '</w:tblBorders></w:tblPr></w:style>'
    '</w:styles>';

const _contentTypes =
    '$_xmlDeclaration'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" '
    'ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/word/document.xml" ContentType="application/'
    'vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
    '<Override PartName="/word/styles.xml" ContentType="application/'
    'vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
    '<Override PartName="/word/numbering.xml" ContentType="application/'
    'vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>'
    '</Types>';

const _relationships =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

const _packageRelationships =
    '$_xmlDeclaration'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="$_relationships/officeDocument" '
    'Target="word/document.xml"/></Relationships>';

const _documentRelationships =
    '$_xmlDeclaration'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="$_relationships/styles" Target="styles.xml"/>'
    '<Relationship Id="rId2" Type="$_relationships/numbering" '
    'Target="numbering.xml"/></Relationships>';

/// [entries] as a zip, each stored as it is, dated 1 January 1980, the
/// earliest date a zip can hold, with no extra fields: the bytes depend on
/// the entries alone, not on the clock, the time zone or a compressor.
Uint8List _storedZip(List<(String, List<int>)> entries) {
  const dosDate = (0 << 9) | (1 << 5) | 1;
  const dosTime = 0;
  final out = BytesBuilder(copy: false);
  final central = BytesBuilder(copy: false);
  for (final (name, data) in entries) {
    final nameBytes = utf8.encode(name);
    final crc = getCrc32(data);
    final offset = out.length;
    final fields = ByteData(26)
      ..setUint16(0, 20, Endian.little) // version needed: 2.0
      ..setUint16(2, 0x0800, Endian.little) // names are UTF-8
      ..setUint16(4, 0, Endian.little) // stored
      ..setUint16(6, dosTime, Endian.little)
      ..setUint16(8, dosDate, Endian.little)
      ..setUint32(10, crc, Endian.little)
      ..setUint32(14, data.length, Endian.little)
      ..setUint32(18, data.length, Endian.little)
      ..setUint16(22, nameBytes.length, Endian.little)
      ..setUint16(24, 0, Endian.little);
    out
      ..add(const [0x50, 0x4b, 0x03, 0x04])
      ..add(fields.buffer.asUint8List())
      ..add(nameBytes)
      ..add(data);
    final record = ByteData(42)
      ..setUint16(0, 20, Endian.little) // made by: 2.0, MS-DOS
      ..setUint16(2, 20, Endian.little)
      ..setUint16(4, 0x0800, Endian.little)
      ..setUint16(6, 0, Endian.little)
      ..setUint16(8, dosTime, Endian.little)
      ..setUint16(10, dosDate, Endian.little)
      ..setUint32(12, crc, Endian.little)
      ..setUint32(16, data.length, Endian.little)
      ..setUint32(20, data.length, Endian.little)
      ..setUint16(24, nameBytes.length, Endian.little)
      ..setUint32(38, offset, Endian.little);
    central
      ..add(const [0x50, 0x4b, 0x01, 0x02])
      ..add(record.buffer.asUint8List())
      ..add(nameBytes);
  }
  final centralOffset = out.length;
  final centralBytes = central.takeBytes();
  out.add(centralBytes);
  final end = ByteData(18)
    ..setUint16(4, entries.length, Endian.little)
    ..setUint16(6, entries.length, Endian.little)
    ..setUint32(8, centralBytes.length, Endian.little)
    ..setUint32(12, centralOffset, Endian.little);
  out
    ..add(const [0x50, 0x4b, 0x05, 0x06])
    ..add(end.buffer.asUint8List());
  return out.takeBytes();
}
