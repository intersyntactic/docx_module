/// The one user allowed to connect: the web request driver's, by uid, as
/// the socket unit's `Environment=DOCX_READER_CALLER=<uid>` gives it.
final class AllowedCaller {
  const AllowedCaller._(this.userId);

  /// The environment variable the uid is read from.
  static const variable = 'DOCX_READER_CALLER';

  final int userId;

  /// The caller [environment] names, or null when it names none, or a uid
  /// no real user has: root's 0, `nobody`'s 65534, and the two all-ones
  /// values a kernel uses for "no user".
  static AllowedCaller? from(Map<String, String> environment) =>
      switch (int.tryParse(environment[variable] ?? '')) {
        final uid? when uid > 0 && uid < 0xFFFFFFFE && uid != 65534 =>
          AllowedCaller._(uid),
        _ => null,
      };

  /// Whether [connected], the uid the kernel names, is this caller.
  bool admits(int? connected) => connected == userId;
}
