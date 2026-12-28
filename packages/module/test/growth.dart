import 'package:test/test.dart';

/// Fails unless [work]'s time grows about in line with its input's size:
/// 16 times the input takes about 16 times as long when time is linear in
/// size, and about 256 times when it is quadratic, so the limit is 64.
///
/// Other work on the machine can make one measurement look quadratic, so
/// this measures up to ten times and passes at the first under the limit.
/// It starts no new measurement after 20 seconds, so quadratic work fails
/// rather than running on.
/// Each size counts its fastest of three runs, so a slow run of the small
/// one can't hide quadratic growth.
void expectLinearTime(void Function(int size) work, {required int from}) {
  work(from);
  final growths = <double>[];
  final watch = Stopwatch()..start();
  while (growths.length < 10 && watch.elapsed < const Duration(seconds: 20)) {
    final growth = _fastest(work, from * 16) / _fastest(work, from);
    if (growth < 64) return;
    growths.add(growth);
  }
  fail('16 times the input took these many times as long: $growths');
}

int _fastest(void Function(int size) work, int size) =>
    [for (var run = 0; run < 3; run++) _microseconds(work, size)]
        .reduce((a, b) => a < b ? a : b);

int _microseconds(void Function(int size) work, int size) {
  final watch = Stopwatch()..start();
  work(size);
  return watch.elapsedMicroseconds;
}
