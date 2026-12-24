import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_docx_reader/is_docx_reader.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    as program;
import 'package:test/test.dart';

List<int> _docx(String markdown) => switch (buildDocxFromMarkdown(markdown)) {
  DocxBuilt(:final bytes) => bytes,
  DocxBuildRefused() => throw StateError('the fixture is refused'),
};

Stream<List<int>> _input(List<int> bytes, {int chunk = 7}) async* {
  for (var i = 0; i < bytes.length; i += chunk) {
    yield bytes.sublist(i, i + chunk > bytes.length ? bytes.length : i + chunk);
  }
}

List<String> _args(int offset, int maxChars) => [
  '--offset',
  '$offset',
  '--max-chars',
  '$maxChars',
];

ReaderWindow _windowRun(ReaderRun run) => switch (run) {
  final ReaderWindow window => window,
  ReaderRefused(:final reason) => fail('refused: ${reason.name}'),
};

program.TextWindow _window(ReaderRun run) => _windowRun(run).window;

DocxRefusalReason _refused(ReaderRun run) => switch (run) {
  ReaderRefused(:final reason) => reason,
  ReaderWindow() => fail('a window'),
};

void main() {
  group('readOne', () {
    test('cuts a window of the text', () async {
      final window = _window(
        await readOne(_input(_docx('# Title\n\nBody text.')), _args(2, 5)),
      );
      expect(
        (window.text, window.start, window.end, window.total),
        ('Title', 2, 7, 19),
      );
    });

    test('counts in code points', () async {
      final window = _window(
        await readOne(_input(_docx('\u{1F600}' * 10)), _args(3, 4)),
      );
      expect(window.text, '\u{1F600}' * 4);
      expect((window.start, window.end, window.total), (3, 7, 10));
    });

    test('gives an empty window at the end for an offset past it', () async {
      final window = _window(
        await readOne(_input(_docx('Short.')), _args(500, 10)),
      );
      expect((window.text, window.start, window.end), ('', 6, 6));
    });

    test('refuses what is not a Word document', () async {
      expect(
        _refused(await readOne(_input(utf8.encode('not a zip')), _args(0, 9))),
        DocxRefusalReason.notWordDocument,
      );
    });

    test('refuses a file past the input limit, without reading on', () async {
      const limits = DocxLimits(inputBytes: 100);
      expect(
        _refused(
          await readOne(
            _input(List.filled(101, 0)),
            _args(0, 9),
            limits: limits,
          ),
        ),
        DocxRefusalReason.inputTooLarge,
      );
    });

    test('refuses any arguments but --offset O --max-chars M', () async {
      for (final args in [
        <String>[],
        ['--offset', '0'],
        ['--offset', '0', '--max-chars', '0'],
        ['--offset', '0', '--max-chars', '${maxWindowChars + 1}'],
        ['--offset', '-1', '--max-chars', '5'],
        ['--offset', '01', '--max-chars', '5'],
        ['--offset', '+1', '--max-chars', '5'],
        ['--offset', '1.0', '--max-chars', '5'],
        ['--offset', '0', '--offset', '5'],
        ['--offset', '0', '--max-chars', '5', '--extra', '1'],
        ['--offset=0', '--max-chars=5', 'x', 'y'],
        ['--offset', '0', '--max-chars', '5', '/etc/passwd'],
      ]) {
        expect(
          _refused(await readOne(_input(_docx('x')), args)),
          DocxRefusalReason.requestInvalid,
          reason: '$args',
        );
      }
    });

    test('takes the two flags in either order', () async {
      expect(
        _window(
          await readOne(_input(_docx('Hello')), [
            '--max-chars',
            '3',
            '--offset',
            '1',
          ]),
        ).text,
        'ell',
      );
    });
  });

  test('refuses as timedOut when input stalls before it ends', () async {
    final stalled = StreamController<List<int>>();
    stalled.add(_docx('Hello').sublist(0, 10));
    expect(
      _refused(
        await readOne(
          stalled.stream,
          _args(0, 5),
          timeLimit: const Duration(milliseconds: 200),
        ),
      ),
      DocxRefusalReason.timedOut,
    );
    await stalled.close();
  });

  group('the lines it prints', () {
    test('a window: text, start, end, total and the release', () async {
      final window = _windowRun(
        await readOne(_input(_docx('Hello')), _args(1, 3)),
      );
      expect(JsonObject.decode(window.toJsonLine()), {
        'window': {'text': 'ell', 'start': 1, 'end': 4, 'total': 5},
        'release': {'name': 'is_docx_reader', 'version': '0.3.0'},
      });
    });

    test('a refusal: only an identifier and the release', () async {
      final refused = await readOne(_input([1, 2, 3]), _args(0, 1));
      expect(JsonObject.decode(refused.toJsonLine()), {
        'refused': 'notWordDocument',
        'release': {'name': 'is_docx_reader', 'version': '0.3.0'},
      });
    });
  });

  group('the program driver reads back', () {
    test('a window line as a TextWindowRead', () async {
      final line = _windowRun(
        await readOne(_input(_docx('\u{1F600} and \\[x]')), _args(0, 50)),
      ).toJsonLine();
      final read = program.TextWindowRead.readProgramLine(line);
      expect(read, isNotNull);
      expect(read!.release.name, 'is_docx_reader');
      expect(
        read.window.end - read.window.start,
        read.window.text.runes.length,
      );
    });

    test('every refusal line as a ProgramRefused', () async {
      for (final reason in DocxRefusalReason.values) {
        expect(
          program.RefusalIdentifier.parse(reason.name),
          isNotNull,
          reason: reason.name,
        );
      }
      final line = (await readOne(_input([1]), _args(0, 1))).toJsonLine();
      expect(
        program.ProgramRefused.readProgramLine(line)?.reason.value,
        'notWordDocument',
      );
    });
  });

  test('every window the driver accepts: never empty before the end, so '
      'paging by end always moves', () async {
    const markdown =
        '# A heading\n\nText with \\[brackets], \\# hashes, \u{1F600} and '
        '\\\\ backslashes.\n\n- one\n- two \\* star\n\n| a | b |\n'
        '| --- | --- |\n| \\| bar | 2 |';
    final file = _docx(markdown);
    final total = _window(await readOne(_input(file), _args(0, 1000))).total;
    for (var maxChars = 1; maxChars <= 7; maxChars++) {
      for (var offset = 0; offset <= total + 2; offset++) {
        final line = _windowRun(
          await readOne(_input(file), _args(offset, maxChars)),
        ).toJsonLine();
        final read = program.TextWindowRead.readProgramLine(line);
        expect(read, isNotNull, reason: 'offset $offset, maxChars $maxChars');
        final w = read!.window;
        expect(
          w.start < w.end || w.end == w.total,
          isTrue,
          reason: 'offset $offset, maxChars $maxChars',
        );
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('its release is the package version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, startsWith('name: ${readerRelease.name}\n'));
    expect(pubspec, contains('\nversion: ${readerRelease.version}\n'));
  });

  test('it pins is_docx_module exactly', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\n  is_docx_module: $docxModuleVersion\n'));
  });

  group('the program', () {
    Future<(int, String, String)> program(
      List<int> file,
      List<String> args,
    ) async {
      final process = await Process.start(Platform.resolvedExecutable, [
        'run',
        'bin/docx_to_text.dart',
        ...args,
      ]);
      process.stdin.add(file);
      await process.stdin.close();
      final out = await process.stdout.transform(utf8.decoder).join();
      final err = await process.stderr.transform(utf8.decoder).join();
      return (await process.exitCode, out, err);
    }

    test(
      'exits 0 with one window line on stdout and nothing on stderr',
      () async {
        final (code, out, err) = await program(_docx('Hello'), _args(0, 5));
        expect((code, err), (0, ''));
        final lines = out.trim().split('\n');
        expect(lines, hasLength(1));
        expect(JsonObject.decode(lines.single).raw('window'), {
          'text': 'Hello',
          'start': 0,
          'end': 5,
          'total': 5,
        });
      },
    );

    test(
      'on a refusal exits 1, nothing on stdout, one line on stderr',
      () async {
        final (code, out, err) = await program([1, 2, 3], _args(0, 5));
        expect((code, out), (1, ''));
        final lines = err.trim().split('\n');
        expect(lines, hasLength(1));
        expect(
          JsonObject.decode(lines.single).raw('refused'),
          'notWordDocument',
        );
      },
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
