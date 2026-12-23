import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// The uid of the process on the other end of the Unix-domain socket at
/// file descriptor [descriptor], as the kernel recorded it at `connect()`:
/// Linux's `SO_PEERCRED`, macOS's `getpeereid`. Null when the descriptor is
/// not such a socket, the kernel would not say, or the system is neither.
int? connectedUserId(int descriptor) {
  if (Platform.isLinux) return _linux(descriptor);
  if (Platform.isMacOS) return _macos(descriptor);
  return null;
}

typedef _GetSockOptNative = Int32 Function(
  Int32,
  Int32,
  Int32,
  Pointer<Void>,
  Pointer<Uint32>,
);
typedef _GetSockOpt = int Function(
  int,
  int,
  int,
  Pointer<Void>,
  Pointer<Uint32>,
);

/// `SOL_SOCKET`, `SO_PEERCRED`, and `struct ucred { pid; uid; gid; }`, the
/// same on x86-64 and arm64.
const _solSocket = 1;
const _soPeerCred = 17;
const _ucredLength = 12;
const _uidOffset = 4;

int? _linux(int descriptor) {
  final getsockopt = DynamicLibrary.process()
      .lookupFunction<_GetSockOptNative, _GetSockOpt>('getsockopt');
  return using((arena) {
    final ucred = arena<Uint8>(_ucredLength);
    // All ones, so a uid the kernel never wrote reads as (uid_t)-1, not 0.
    for (var i = 0; i < _ucredLength; i++) {
      ucred[i] = 0xFF;
    }
    final length = arena<Uint32>()..value = _ucredLength;
    final failed = getsockopt(
      descriptor,
      _solSocket,
      _soPeerCred,
      ucred.cast(),
      length,
    );
    if (failed != 0 || length.value < _ucredLength) return null;
    return (ucred + _uidOffset).cast<Uint32>().value;
  });
}

typedef _GetPeerEidNative = Int32 Function(
  Int32,
  Pointer<Uint32>,
  Pointer<Uint32>,
);
typedef _GetPeerEid = int Function(int, Pointer<Uint32>, Pointer<Uint32>);

int? _macos(int descriptor) {
  final getpeereid = DynamicLibrary.process()
      .lookupFunction<_GetPeerEidNative, _GetPeerEid>('getpeereid');
  return using((arena) {
    final uid = arena<Uint32>()..value = 0xFFFFFFFF;
    final gid = arena<Uint32>();
    return getpeereid(descriptor, uid, gid) == 0 ? uid.value : null;
  });
}
