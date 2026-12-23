/// When a comment or a tracked change was made, as the document records
/// it: either an instant in UTC, or a clock time with no zone, which is
/// what Word writes in `w:date`.
sealed class RecordedTime {
  const RecordedTime._();

  /// The time [text] spells in ISO 8601, or null when it spells none. One
  /// ending in `Z` or an offset is a [RecordedTimeUtc]; one with neither is
  /// a [RecordedTimeWithoutZone], read without consulting this machine's
  /// zone.
  static RecordedTime? parse(String text) {
    if (_zone.hasMatch(text)) {
      final instant = DateTime.tryParse(text);
      return instant == null ? null : RecordedTimeUtc(instant);
    }
    // Read as UTC so the clock fields come back as written, even in an
    // hour this machine's zone skips.
    final asWritten = DateTime.tryParse('${text}Z');
    return asWritten == null ? null : RecordedTimeWithoutZone(asWritten);
  }

  static final _zone = RegExp(r'(Z|[+-]\d\d(:?\d\d)?)$');

  /// Its ISO 8601 spelling, which [parse] reads back.
  String toJson();
}

/// An instant, as Word's `w16cex:dateUtc` gives it.
final class RecordedTimeUtc extends RecordedTime {
  RecordedTimeUtc(DateTime instant) : instant = instant.toUtc(), super._();

  /// Always in UTC.
  final DateTime instant;

  @override
  String toJson() => instant.toIso8601String();
}

/// A clock time in a zone the document does not name, as Word's `w:date`
/// gives it. Not an instant: the same text means different instants in
/// different zones.
final class RecordedTimeWithoutZone extends RecordedTime {
  /// Keeps [asWritten]'s date and clock fields, and drops its zone.
  RecordedTimeWithoutZone(DateTime asWritten)
    : clock = DateTime.utc(
        asWritten.year,
        asWritten.month,
        asWritten.day,
        asWritten.hour,
        asWritten.minute,
        asWritten.second,
        asWritten.millisecond,
        asWritten.microsecond,
      ),
      super._();

  /// The date and clock fields as written. Held as a UTC [DateTime] only
  /// so no zone shifts them; it is not a UTC instant.
  final DateTime clock;

  @override
  String toJson() {
    final spelled = clock.toIso8601String();
    return spelled.substring(0, spelled.length - 1);
  }
}
