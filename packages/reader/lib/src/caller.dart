import 'package:is_logbook_vocabulary/is_logbook_vocabulary.dart' show UserId;
import 'package:is_unix_socket_user_check/is_unix_socket_user_check.dart';

/// The one user allowed to connect: the web request driver's, by uid, as
/// the socket unit's `Environment=DOCX_READER_CALLER=<uid>` gives it.
final class AllowedCaller {
  const AllowedCaller._(this.user);

  /// The environment variable the uid is read from.
  static const variable = 'DOCX_READER_CALLER';

  final UserId user;

  /// The caller [environment] names, or null when it names none, root's 0,
  /// or a uid [UserId.parse] refuses (`nobody`'s, and the values a kernel
  /// uses for "no user").
  static AllowedCaller? from(Map<String, String> environment) =>
      switch (int.tryParse(environment[variable] ?? '')) {
        final uid? when uid > 0 => switch (UserId.parse(uid)) {
          final user? => AllowedCaller._(user),
          null => null,
        },
        _ => null,
      };

  /// Null when the process connected at file [descriptor] is this caller,
  /// by the uid the kernel recorded at `connect()`; otherwise why not, for
  /// the journal. A descriptor that is no connected Unix-domain socket
  /// (`/dev/null`, a listening socket) is never this caller.
  String? refusalAt(int descriptor, {SocketUserReader? reader}) =>
      switch (SocketUserCheck.only(
        user,
        reader: reader,
      ).decideDescriptor(descriptor)) {
        Allowed() => null,
        NotAllowed(:final seen) =>
          'a caller other than $user (uid $seen): closed unread',
        Unread(:final why) =>
          'standard input is not a connected socket ($why): check the '
              'unit has Accept=yes and StandardInput=socket',
      };
}
