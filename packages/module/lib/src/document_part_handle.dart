/// A kind of document part whose content the document's text does not
/// hold, so the text leaves a hole naming it by a [DocumentPartHandle].
enum DocumentPartKind {
  comment('c'),
  insertion('i'),
  deletion('d'),
  equation('eq'),
  image('im'),
  chart('ch');

  const DocumentPartKind(this.prefix);

  /// The letters a handle of this kind starts with. Two prefixes may share a
  /// first letter (`c` and `ch`); a digit always follows the prefix, so a
  /// whole handle still has one reading.
  final String prefix;
}

/// The handle of one document part, such as `c1` or `im2`: its [kind], and
/// its [number] among the parts of that kind, counted from 1 in reading
/// order. One case per kind, so a part can require its own kind of handle.
///
/// Made only by counting, [first] then [next], so a number below 1 cannot
/// be built. [parse] reads one back from text.
sealed class DocumentPartHandle {
  const DocumentPartHandle._(this.number);

  /// The first part of [kind] in reading order: `c1` for a comment.
  static DocumentPartHandle first(DocumentPartKind kind) => switch (kind) {
    DocumentPartKind.comment => const CommentHandle.first(),
    DocumentPartKind.insertion => const InsertionHandle.first(),
    DocumentPartKind.deletion => const DeletionHandle.first(),
    DocumentPartKind.equation => const EquationHandle.first(),
    DocumentPartKind.image => const ImageHandle.first(),
    DocumentPartKind.chart => const ChartHandle.first(),
  };

  /// The handle [text] spells, or null when it spells none: an unknown
  /// prefix, a number of 0, a leading zero, or anything around it.
  static DocumentPartHandle? parse(String text) {
    final match = _spelling.matchAsPrefix(text);
    if (match == null) return null;
    final prefix = match[1];
    final digits = match[2];
    if (prefix == null || digits == null) return null;
    final number = int.tryParse(digits);
    if (number == null) return null;
    for (final kind in DocumentPartKind.values) {
      if (kind.prefix == prefix) return _numbered(kind, number);
    }
    return null;
  }

  static DocumentPartHandle _numbered(DocumentPartKind kind, int number) =>
      switch (kind) {
        DocumentPartKind.comment => CommentHandle._(number),
        DocumentPartKind.insertion => InsertionHandle._(number),
        DocumentPartKind.deletion => DeletionHandle._(number),
        DocumentPartKind.equation => EquationHandle._(number),
        DocumentPartKind.image => ImageHandle._(number),
        DocumentPartKind.chart => ChartHandle._(number),
      };

  /// Every handle's spelling, for a JSON schema `pattern`:
  /// `^(c|i|d|eq|im|ch)([1-9][0-9]*)$`.
  static final String pattern =
      '^(${DocumentPartKind.values.map((k) => k.prefix).join('|')})'
      r'([1-9][0-9]*)$';

  static final RegExp _spelling = RegExp(pattern);

  DocumentPartKind get kind;

  /// Its place among the parts of [kind], from 1.
  final int number;

  /// The next part of the same kind in reading order: `c2` after `c1`.
  DocumentPartHandle get next;

  /// Its spelling, as the text and a tool's input carry it.
  String toJson() => '${kind.prefix}$number';

  @override
  String toString() => toJson();

  @override
  bool operator ==(Object other) =>
      other is DocumentPartHandle &&
      other.kind == kind &&
      other.number == number;

  @override
  int get hashCode => Object.hash(kind, number);
}

final class CommentHandle extends DocumentPartHandle {
  const CommentHandle.first() : super._(1);
  const CommentHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.comment;

  @override
  CommentHandle get next => CommentHandle._(number + 1);
}

final class InsertionHandle extends DocumentPartHandle {
  const InsertionHandle.first() : super._(1);
  const InsertionHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.insertion;

  @override
  InsertionHandle get next => InsertionHandle._(number + 1);
}

final class DeletionHandle extends DocumentPartHandle {
  const DeletionHandle.first() : super._(1);
  const DeletionHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.deletion;

  @override
  DeletionHandle get next => DeletionHandle._(number + 1);
}

final class EquationHandle extends DocumentPartHandle {
  const EquationHandle.first() : super._(1);
  const EquationHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.equation;

  @override
  EquationHandle get next => EquationHandle._(number + 1);
}

final class ImageHandle extends DocumentPartHandle {
  const ImageHandle.first() : super._(1);
  const ImageHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.image;

  @override
  ImageHandle get next => ImageHandle._(number + 1);
}

final class ChartHandle extends DocumentPartHandle {
  const ChartHandle.first() : super._(1);
  const ChartHandle._(super.number) : super._();

  @override
  DocumentPartKind get kind => DocumentPartKind.chart;

  @override
  ChartHandle get next => ChartHandle._(number + 1);
}
