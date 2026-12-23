import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:test/test.dart';

/// [part] through JSON text and back, as the airlock records it.
DocumentPart roundTrip(DocumentPart part) =>
    DocumentPart.fromJson(JsonObject.decode(jsonEncode(part.toJson())));

JsonObject withField(DocumentPart part, String key, Object? value) =>
    part.toJson().withFields({key: value});

void main() {
  const c1 = CommentHandle.first();
  const im1 = ImageHandle.first();

  final parts = <DocumentPart>[
    CommentPart(
      handle: c1,
      author: 'Priya Raman',
      initials: 'PR',
      date: RecordedTime.parse('2026-11-20T10:00:00'),
      text: 'Is this right?',
      anchoredText: 'eleven fourteenths',
    ),
    CommentPart(
      handle: c1.next,
      author: 'Marcus Bell',
      date: RecordedTime.parse('2026-11-20T23:30:00Z'),
      text: '',
      inReplyTo: c1,
      resolved: true,
    ),
    const InsertionPart(
      handle: InsertionHandle.first(),
      author: 'Marcus Bell',
      text: 'approved',
    ),
    DeletionPart(
      handle: const DeletionHandle.first().next,
      author: 'Marcus Bell',
      date: RecordedTime.parse('2026-11-21T09:15:00+10:00'),
      text: 'draft',
    ),
    const EquationPart(
      handle: EquationHandle.first(),
      omml: '<m:oMath><m:r><m:t>a</m:t></m:r></m:oMath>',
    ),
    EmbeddedImagePart(
      handle: im1,
      mediaType: ImageMediaType.parse('image/x-emf')!,
      bytes: Uint8List.fromList([0, 1, 2, 255]),
      altText: 'A bar chart',
      title: 'Figure 1',
    ),
    LinkedImagePart(
      handle: im1.next,
      target: Uri.parse('https://example.com/logo.png'),
    ),
    const ChartPart(handle: ChartHandle.first(), chartXml: '<c:chartSpace/>'),
  ];

  group('handles', () {
    test('next keeps the case, so a part can still require it', () {
      final CommentHandle c2 = c1.next;
      final ImageHandle im2 = im1.next;
      expect([c2.toJson(), im2.toJson()], ['c2', 'im2']);
    });

    test('count from 1 by kind', () {
      expect(c1.toJson(), 'c1');
      expect(c1.next.toJson(), 'c2');
      expect(c1.next.next.number, 3);
      expect(
        [
          for (final kind in DocumentPartKind.values)
            DocumentPartHandle.first(kind).toJson(),
        ],
        ['c1', 'i1', 'd1', 'eq1', 'im1', 'ch1'],
      );
    });

    test('first(kind) gives the case for its kind', () {
      for (final kind in DocumentPartKind.values) {
        expect(DocumentPartHandle.first(kind).kind, kind);
      }
      expect(
        DocumentPartHandle.first(DocumentPartKind.chart),
        isA<ChartHandle>(),
      );
    });

    test('parse reads back every spelling it makes', () {
      for (final kind in DocumentPartKind.values) {
        var handle = DocumentPartHandle.first(kind);
        for (var i = 0; i < 12; i++) {
          expect(DocumentPartHandle.parse(handle.toJson()), handle);
          handle = handle.next;
        }
      }
    });

    test('parse tells kinds that share a first letter apart', () {
      expect(DocumentPartHandle.parse('c3'), isA<CommentHandle>());
      expect(DocumentPartHandle.parse('ch3'), isA<ChartHandle>());
      expect(DocumentPartHandle.parse('i3'), isA<InsertionHandle>());
      expect(DocumentPartHandle.parse('im3'), isA<ImageHandle>());
    });

    test('parse returns null for anything that is not a handle', () {
      for (final text in [
        '',
        'c',
        'c0',
        'c01',
        'c-1',
        'C1',
        ' c1',
        'c1 ',
        'c1x',
        'x1',
        'h1',
        '[^1]',
        'e1',
        'c99999999999999999999999',
      ]) {
        expect(DocumentPartHandle.parse(text), isNull, reason: text);
      }
    });

    test('the pattern is the one a tool input schema carries', () {
      expect(DocumentPartHandle.pattern, r'^(c|i|d|eq|im|ch)([1-9][0-9]*)$');
    });

    test('equal by kind and number', () {
      expect(im1.next, DocumentPartHandle.parse('im2'));
      expect(im1.hashCode, DocumentPartHandle.parse('im1').hashCode);
      expect(
        DocumentPartHandle.parse('c1'),
        isNot(DocumentPartHandle.parse('ch1')),
      );
    });
  });

  group('JSON', () {
    test('every case reads back as itself', () {
      for (final part in parts) {
        final back = roundTrip(part);
        expect(back.runtimeType, part.runtimeType);
        expect(back.toJson(), part.toJson());
      }
    });

    test('the handle says the case, with no other kind field', () {
      expect(parts.first.toJson()['handle'], 'c1');
      expect(parts.first.toJson().containsKey('kind'), isFalse);
    });

    test('an extra field is refused', () {
      for (final part in parts) {
        expect(
          () => DocumentPart.fromJson(withField(part, 'extra', 1)),
          throwsFormatException,
          reason: '${part.runtimeType}',
        );
      }
    });

    test('a missing or malformed field is refused', () {
      final comment = parts.first.toJson();
      for (final bad in [
        comment.without({'handle'}),
        comment.without({'author'}),
        comment.without({'resolved'}),
        comment.withFields({'handle': 'c0'}),
        comment.withFields({'date': 'yesterday'}),
        comment.withFields({'inReplyTo': 'im1'}),
        withField(parts[5], 'bytes', 'not base64!'),
        withField(parts[5], 'mediaType', 'png'),
        withField(parts[5], 'stored', 'pasted'),
        parts[5].toJson().without({'stored'}),
      ]) {
        expect(
          () => DocumentPart.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });

    test('a refusal never repeats what the sender wrote', () {
      // Invalid for every parser below: base64 alone takes `-` as a digit.
      const sent = 'sender words!';
      for (final bad in [
        withField(parts.first, sent, 1),
        withField(parts[5], 'stored', sent),
        withField(parts.first, 'inReplyTo', sent),
        withField(parts.first, 'handle', sent),
        withField(parts.first, 'date', sent),
        withField(parts[5], 'mediaType', sent),
        withField(parts[5], 'bytes', sent),
      ]) {
        expect(
          () => DocumentPart.fromJson(bad),
          throwsA(
            isA<JsonFieldException>().having(
              (e) => e.toString(),
              'everything it prints',
              allOf(contains('FormatException: '), isNot(contains(sent))),
            ),
          ),
          reason: '$bad',
        );
      }
    });

    test('an optional field present as null reads as absent', () {
      final comment = parts[1].toJson().withFields({
        'initials': null,
        'date': null,
        'anchoredText': null,
        'inReplyTo': null,
      });
      expect(
        DocumentPart.fromJson(comment).toJson(),
        parts[1].toJson().without({'date', 'inReplyTo'}),
      );
    });

    test('a field from another case is refused', () {
      expect(
        () => DocumentPart.fromJson(withField(parts[2], 'omml', '<m:oMath/>')),
        throwsFormatException,
      );
      expect(
        () => DocumentPart.fromJson(withField(parts[6], 'bytes', 'AAEC')),
        throwsFormatException,
      );
    });
  });

  group('RecordedTime', () {
    test('a time with no zone keeps its clock fields', () {
      final t = RecordedTime.parse('2026-11-20T10:00:00')!;
      expect(t, isA<RecordedTimeWithoutZone>());
      expect((t as RecordedTimeWithoutZone).clock.hour, 10);
      expect(t.toJson(), '2026-11-20T10:00:00.000');
      expect(RecordedTime.parse(t.toJson())?.toJson(), t.toJson());
    });

    test('a clock time some zones skip is kept as written', () {
      // Sydney skips 02:00 to 03:00 on this day.
      final t = RecordedTime.parse('2026-10-04T02:30:00');
      expect(t?.toJson(), '2026-10-04T02:30:00.000');
    });

    test('a zoned time is an instant in UTC', () {
      final t = RecordedTime.parse('2026-11-21T09:15:00+10:00')!;
      expect(t, isA<RecordedTimeUtc>());
      expect(t.toJson(), '2026-11-20T23:15:00.000Z');
      expect(RecordedTime.parse(t.toJson())?.toJson(), t.toJson());
    });

    test('anything else is null', () {
      expect(RecordedTime.parse('yesterday'), isNull);
      expect(RecordedTime.parse(''), isNull);
    });
  });

  group('ImageMediaType', () {
    test('a known type is its format, case ignored', () {
      expect(switch (ImageMediaType.parse('IMAGE/PNG')) {
        KnownImageMediaType(:final format) => format,
        _ => null,
      }, ImageFormat.png);
    });

    test('another spelling of a format reads as it', () {
      expect(ImageMediaType.parse('image/emf')?.toJson(), 'image/x-emf');
    });

    test('an unknown type is kept as other', () {
      final other = ImageMediaType.parse('image/x-pict');
      expect(other, isA<OtherImageMediaType>());
      expect(other?.toJson(), 'image/x-pict');
    });

    test('something that is not a media type is null', () {
      for (final text in ['', 'png', 'image/', '/png', 'image png']) {
        expect(ImageMediaType.parse(text), isNull, reason: text);
      }
    });
  });
}
