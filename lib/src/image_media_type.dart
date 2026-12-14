/// An image format a document commonly stores, by its media type.
enum ImageFormat {
  png('image/png'),
  jpeg('image/jpeg'),
  gif('image/gif'),
  bmp('image/bmp'),
  tiff('image/tiff'),
  webp('image/webp'),
  svg('image/svg+xml'),

  /// Windows Enhanced Metafile, a vector format Word often stores and few
  /// readers open.
  emf('image/x-emf', alsoSpelled: 'image/emf'),

  /// Windows Metafile, EMF's older form.
  wmf('image/x-wmf', alsoSpelled: 'image/wmf');

  const ImageFormat(this.mediaType, {this.alsoSpelled});

  final String mediaType;

  /// Another media type the format goes by, read as this one.
  final String? alsoSpelled;
}

/// The media type of an image as the document's `[Content_Types].xml`
/// gives it: a format named in [ImageFormat], or any other.
sealed class ImageMediaType {
  const ImageMediaType._();

  /// The media type [text] spells, case ignored, or null when it is not
  /// `type/subtype` with optional `;` parameters.
  static ImageMediaType? parse(String text) {
    final lower = text.trim().toLowerCase();
    if (!_spelling.hasMatch(lower)) return null;
    for (final format in ImageFormat.values) {
      if (format.mediaType == lower || format.alsoSpelled == lower) {
        return KnownImageMediaType(format);
      }
    }
    return OtherImageMediaType._(lower);
  }

  static final _spelling = RegExp(
    r"^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+(\s*;.*)?$",
  );

  /// Its spelling, which [parse] reads back.
  String toJson();
}

final class KnownImageMediaType extends ImageMediaType {
  const KnownImageMediaType(this.format) : super._();

  final ImageFormat format;

  @override
  String toJson() => format.mediaType;
}

/// A media type no [ImageFormat] names, as [spelling] in lower case.
final class OtherImageMediaType extends ImageMediaType {
  const OtherImageMediaType._(this.spelling) : super._();

  final String spelling;

  @override
  String toJson() => spelling;
}
