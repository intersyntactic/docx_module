import 'dart:convert';
import 'dart:io';

import 'package:checked_json/checked_json.dart';
import 'package:is_docx_module/is_docx_module.dart';
import 'package:is_docx_writer/is_docx_writer.dart';
import 'package:is_program_request_vocabulary/is_program_request_vocabulary.dart'
    as program;
import 'package:test/test.dart';

Stream<List<int>> _input(List<int> bytes, {int chunk = 7}) async* {
  for (var i = 0; i < bytes.length; i += chunk) {
    yield bytes.sublist(i, i + chunk > bytes.length ? bytes.length : i + chunk);
  }
}

Future<WriterRun> _run(String markdown) =>
    writeOne(_input(utf8.encode(markdown)));

WriterRefused _refused(WriterRun run) => switch (run) {
  final WriterRefused refused => refused,
  Written() => fail('written'),
};

void main() {
  group('writeOne', () {
    test('writes the bytes buildDocxFromMarkdown builds', () async {
      const markdown = '# Report\n\nA paragraph, ünïcödé.\n\n- one\n- two';
      expect(
        switch (await _run(markdown)) {
          Written(:final bytes) => bytes,
          WriterRefused() => fail('refused'),
        },
        switch (buildDocxFromMarkdown(markdown)) {
          DocxBuilt(:final bytes) => bytes,
          DocxBuildRefused() => fail('refused'),
        },
      );
    });

    test('refuses Markdown it does not take, by identifier and line', () async {
      final refused = _refused(await _run('a\n\n**bold**'));
      expect((refused.identifier, refused.line), ('formatting', 3));
    });

    test('names no line when the refusal is about the whole text', () async {
      final refused = _refused(await _run(''));
      expect((refused.identifier, refused.line), ('empty', null));
      expect(
        JsonObject.decode(refused.toJsonLine()).keys,
        isNot(contains('line')),
      );
    });

    test('refuses input that is not UTF-8', () async {
      final refused = _refused(await writeOne(_input([0x61, 0xFF, 0x62])));
      expect((refused.identifier, refused.line), ('notUtf8', null));
    });

    test(
      'refuses input past maxInputBytes as tooLarge, without reading on',
      () async {
        var given = 0;
        Stream<List<int>> endless() async* {
          while (true) {
            given += 1 << 16;
            yield List.filled(1 << 16, 0x61);
          }
        }

        final refused = _refused(await writeOne(endless()));
        expect(refused.identifier, 'tooLarge');
        expect(given, lessThanOrEqualTo(maxInputBytes + (1 << 16)));
      },
    );

    test('its refusal line holds only the identifier, the line and the '
        'release', () async {
      final line = JsonObject.decode(
        _refused(await _run('a\n\n**bold**')).toJsonLine(),
      );
      expect(line, {
        'refused': 'formatting',
        'line': 3,
        'release': {'name': 'is_docx_writer', 'version': '0.1.0'},
      });
    });
  });

  test('the program driver reads every refusal line back as a '
      'ProgramRefused', () async {
    for (final reason in [
      ...MarkdownRefusalReason.values.map((r) => r.name),
      ...WriterInputRefusal.values.map((r) => r.name),
    ]) {
      expect(
        program.RefusalIdentifier.parse(reason),
        isNotNull,
        reason: reason,
      );
    }
    final read = program.ProgramRefused.readProgramLine(
      _refused(await _run('a\n\n**bold**')).toJsonLine(),
    );
    expect((read?.reason.value, read?.line), ('formatting', 3));
  });

  test('its release is the package version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, startsWith('name: ${writerRelease.name}\n'));
    expect(pubspec, contains('\nversion: ${writerRelease.version}\n'));
  });

  test('it pins is_docx_module exactly', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('\n  is_docx_module: $docxModuleVersion\n'));
  });

  group('the program', () {
    Future<ProcessResult> program(List<int> stdinBytes) async {
      final process = await Process.start(Platform.resolvedExecutable, [
        'run',
        'bin/markdown_to_docx.dart',
      ]);
      process.stdin.add(stdinBytes);
      await process.stdin.close();
      final out = await process.stdout.fold(<int>[], (a, b) => a..addAll(b));
      final err = await process.stderr.transform(utf8.decoder).join();
      return ProcessResult(process.pid, await process.exitCode, out, err);
    }

    test(
      'exits 0 with a whole .docx on stdout and nothing on stderr',
      () async {
        final result = await program(utf8.encode('# Hello\n\nWorld.'));
        expect(result.exitCode, 0);
        expect(result.stderr, isEmpty);
        final bytes = result.stdout as List<int>; // cast-ok: collected above
        expect(WordDocument.read(bytes).text, '# Hello\n\nWorld.');
      },
    );

    test('on a refusal exits 1, writes nothing on stdout, and one line on '
        'stderr', () async {
      final result = await program(utf8.encode('a\n\n**bold**'));
      expect(result.exitCode, 1);
      expect(result.stdout, isEmpty);
      final lines = (result.stderr as String).trim().split(
        '\n',
      ); // cast-ok: joined above
      expect(lines, hasLength(1));
      expect(JsonObject.decode(lines.single).raw('refused'), 'formatting');
    });
  }, timeout: const Timeout(Duration(minutes: 2)));
}
