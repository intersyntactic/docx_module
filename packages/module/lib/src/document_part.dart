import 'dart:convert';
import 'dart:typed_data';

import 'package:checked_json/checked_json.dart';

import 'document_part_handle.dart';
import 'image_media_type.dart';
import 'recorded_time.dart';

/// One part of a document whose content its text does not hold, as read
/// back by its [handle]. Each kind is its own case and takes only its own
/// kind of handle, so a comment cannot carry an image's handle.
sealed class DocumentPart {
  const DocumentPart();

  /// [json] as a [DocumentPart], read strictly: its `handle` says which
  /// case it is, and a field missing, extra or of the wrong type is a
  /// [JsonFieldException]. A refusal never repeats what the sender wrote.
  factory DocumentPart.fromJson(JsonObject json) => json.strictly(
    (r) => switch (r.parsed(
      'handle',
      DocumentPartHandle.parse,
      const WantedPhrase('a document part handle'),
    )) {
      final CommentHandle handle => CommentPart._read(handle, r),
      final InsertionHandle handle => InsertionPart._read(handle, r),
      final DeletionHandle handle => DeletionPart._read(handle, r),
      final EquationHandle handle => EquationPart._read(handle, r),
      final ImageHandle handle => ImagePart._read(handle, r),
      final ChartHandle handle => ChartPart._read(handle, r),
    },
  );

  DocumentPartHandle get handle;

  /// This part as JSON, which [DocumentPart.fromJson] reads back.
  JsonObject toJson();
}

/// A comment. A reply is a comment of its own, with its own handle, and
/// names the comment it answers in [inReplyTo].
final class CommentPart extends DocumentPart {
  const CommentPart({
    required this.handle,
    required this.author,
    this.initials,
    this.date,
    required this.text,
    this.anchoredText,
    this.inReplyTo,
    this.resolved = false,
  });

  factory CommentPart._read(CommentHandle handle, RecordingJsonReader r) =>
      CommentPart(
        handle: handle,
        author: r.string('author'),
        initials: r.stringOrNull('initials'),
        date: _dateOrNull(r),
        text: r.string('text'),
        anchoredText: r.stringOrNull('anchoredText'),
        inReplyTo: r.parsedOrNull(
          'inReplyTo',
          (text) => switch (DocumentPartHandle.parse(text)) {
            final CommentHandle comment => comment,
            null ||
            InsertionHandle() ||
            DeletionHandle() ||
            EquationHandle() ||
            ImageHandle() ||
            ChartHandle() => null,
          },
          const WantedPhrase('a comment handle'),
        ),
        resolved: r.boolean('resolved'),
      );

  @override
  final CommentHandle handle;

  final String author;
  final String? initials;

  /// Null when the document records none.
  final RecordedTime? date;

  /// The comment's own words, which may be empty, read as the body is: in
  /// light Markdown with the reader's markers, and the comment's own text
  /// escaped as `backslashEscapingSentence` says.
  final String text;

  /// The document's text the comment is anchored to, which may run across
  /// paragraphs and include deleted text, as the document holds it: no
  /// markers and no escaping. Null for a comment on a point.
  final String? anchoredText;

  /// The comment this one replies to; null for one that starts a thread.
  final CommentHandle? inReplyTo;

  /// Marked done in Word.
  final bool resolved;

  @override
  JsonObject toJson() => JsonObject.of({
    'handle': handle.toJson(),
    'author': author,
    'initials': ?initials,
    'date': ?date?.toJson(),
    'text': text,
    'anchoredText': ?anchoredText,
    'inReplyTo': ?inReplyTo?.toJson(),
    'resolved': resolved,
  });
}

/// Text a tracked change put into the document.
final class InsertionPart extends DocumentPart {
  const InsertionPart({
    required this.handle,
    required this.author,
    this.date,
    required this.text,
  });

  factory InsertionPart._read(InsertionHandle handle, RecordingJsonReader r) =>
      InsertionPart(
        handle: handle,
        author: r.string('author'),
        date: _dateOrNull(r),
        text: r.string('text'),
      );

  @override
  final InsertionHandle handle;

  final String author;

  /// Null when the document records none.
  final RecordedTime? date;

  /// The text inserted, now in the document, as the document holds it: no
  /// markers and no escaping. Empty when what was inserted is not text,
  /// such as an image.
  final String text;

  @override
  JsonObject toJson() => _trackedChangeJson(handle, author, date, text);
}

/// Text a tracked change took out of the document.
final class DeletionPart extends DocumentPart {
  const DeletionPart({
    required this.handle,
    required this.author,
    this.date,
    required this.text,
  });

  factory DeletionPart._read(DeletionHandle handle, RecordingJsonReader r) =>
      DeletionPart(
        handle: handle,
        author: r.string('author'),
        date: _dateOrNull(r),
        text: r.string('text'),
      );

  @override
  final DeletionHandle handle;

  final String author;

  /// Null when the document records none.
  final RecordedTime? date;

  /// The text deleted, no longer in the document, as the document held it:
  /// no markers and no escaping. Empty when what was deleted is not text.
  final String text;

  @override
  JsonObject toJson() => _trackedChangeJson(handle, author, date, text);
}

/// An equation, as the document stores it.
final class EquationPart extends DocumentPart {
  const EquationPart({required this.handle, required this.omml});

  factory EquationPart._read(EquationHandle handle, RecordingJsonReader r) =>
      EquationPart(handle: handle, omml: r.string('omml'));

  @override
  final EquationHandle handle;

  /// The `m:oMath` element as stored, in Office Math Markup.
  final String omml;

  @override
  JsonObject toJson() =>
      JsonObject.of({'handle': handle.toJson(), 'omml': omml});
}

/// An image: its bytes are in the document, or it links to them outside.
sealed class ImagePart extends DocumentPart {
  const ImagePart({required this.handle, this.altText, this.title});

  factory ImagePart._read(ImageHandle handle, RecordingJsonReader r) =>
      switch (r.oneOf('stored', _ImageStorage.values, (s) => s.spelling)) {
        _ImageStorage.embedded => EmbeddedImagePart._read(handle, r),
        _ImageStorage.linked => LinkedImagePart._read(handle, r),
      };

  @override
  final ImageHandle handle;

  /// The description a reader of the document is given in its place.
  final String? altText;

  final String? title;
}

/// An image whose bytes are in the document.
final class EmbeddedImagePart extends ImagePart {
  const EmbeddedImagePart({
    required super.handle,
    required this.mediaType,
    required this.bytes,
    super.altText,
    super.title,
  });

  factory EmbeddedImagePart._read(ImageHandle handle, RecordingJsonReader r) =>
      EmbeddedImagePart(
        handle: handle,
        mediaType: r.parsed(
          'mediaType',
          ImageMediaType.parse,
          const WantedPhrase('a media type'),
        ),
        bytes: r.parsed('bytes', base64Decode, const WantedPhrase('base64')),
        altText: r.stringOrNull('altText'),
        title: r.stringOrNull('title'),
      );

  final ImageMediaType mediaType;

  /// The image as stored, unconverted.
  final Uint8List bytes;

  @override
  JsonObject toJson() => JsonObject.of({
    'handle': handle.toJson(),
    'stored': _ImageStorage.embedded.spelling,
    'mediaType': mediaType.toJson(),
    'bytes': base64Encode(bytes),
    'altText': ?altText,
    'title': ?title,
  });
}

/// An image the document links to rather than holds, so it has no bytes.
final class LinkedImagePart extends ImagePart {
  const LinkedImagePart({
    required super.handle,
    required this.target,
    super.altText,
    super.title,
  });

  factory LinkedImagePart._read(ImageHandle handle, RecordingJsonReader r) =>
      LinkedImagePart(
        handle: handle,
        target: r.parsed('target', Uri.tryParse, const WantedPhrase('a URI')),
        altText: r.stringOrNull('altText'),
        title: r.stringOrNull('title'),
      );

  /// Where the image's bytes are.
  final Uri target;

  @override
  JsonObject toJson() => JsonObject.of({
    'handle': handle.toJson(),
    'stored': _ImageStorage.linked.spelling,
    'target': target.toString(),
    'altText': ?altText,
    'title': ?title,
  });
}

/// A chart, as its part's XML: its type, title, and the cached copies of
/// its series names, categories and values.
final class ChartPart extends DocumentPart {
  const ChartPart({required this.handle, required this.chartXml});

  factory ChartPart._read(ChartHandle handle, RecordingJsonReader r) =>
      ChartPart(handle: handle, chartXml: r.string('chartXml'));

  @override
  final ChartHandle handle;

  /// The chart part (`word/charts/chartN.xml`) as stored.
  final String chartXml;

  @override
  JsonObject toJson() =>
      JsonObject.of({'handle': handle.toJson(), 'chartXml': chartXml});
}

/// Where an image's bytes are, which its JSON's `stored` field names.
enum _ImageStorage {
  embedded('embedded'),
  linked('linked');

  const _ImageStorage(this.spelling);

  /// How the `stored` field writes it, kept apart from the Dart name so a
  /// rename cannot change the JSON.
  final String spelling;
}

JsonObject _trackedChangeJson(
  DocumentPartHandle handle,
  String author,
  RecordedTime? date,
  String text,
) => JsonObject.of({
  'handle': handle.toJson(),
  'author': author,
  'date': ?date?.toJson(),
  'text': text,
});

RecordedTime? _dateOrNull(RecordingJsonReader r) => r.parsedOrNull(
  'date',
  RecordedTime.parse,
  const WantedPhrase('an ISO 8601 time'),
);
