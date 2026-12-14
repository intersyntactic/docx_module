import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

/// Every URI a source's directives name, in every branch, as written.
///
/// Read from the parse tree, which knows comments, strings and metadata, so
/// none of them can hide a directive or cut one short. The tree keeps every
/// branch of a conditional import (the element model keeps only the one it
/// picked), and `import 'stub.dart' if (dart.library.io) 'dart:io';` names
/// both.
Iterable<StringLiteral> directiveUris(String source) sync* {
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  // Over every directive, unfiltered and exhaustive, so a new kind of
  // directive stops this compiling.
  for (final directive in unit.directives) {
    yield* switch (directive) {
      NamespaceDirective(:final uri, :final configurations) => [
        uri,
        for (final branch in configurations) branch.uri,
      ],
      PartDirective(:final uri) => [uri],
      LibraryDirective() || PartOfDirective() => const <StringLiteral>[],
    };
  }
}

/// The packages lib may use: each is pure Dart and touches nothing outside
/// the program.
bool _allowedPackage(String name) =>
    const {'archive', 'checked_json', 'path', 'xml'}.contains(name);

bool _allowed(String target) {
  final uri = Uri.parse(target);
  return switch (uri.scheme) {
    // No dart:io, dart:isolate or dart:ffi: reading a document starts no
    // process and opens no file, so it runs on every Flutter target.
    'dart' => const {
      'dart:core',
      'dart:collection',
      'dart:convert',
      'dart:math',
      'dart:typed_data',
    }.contains(target),
    'package' => _allowedPackage(uri.pathSegments.first),
    '' => !uri.isAbsolute && !uri.pathSegments.contains('..'),
    _ => false,
  };
}

void main() {
  test('lib imports only pure dart: libraries, archive, checked_json, path and xml', () {
    final violations = <String>[];
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final literal in directiveUris(file.readAsStringSync())) {
        // Null when the URI is not one plain string, so cannot be checked.
        final target = literal.stringValue;
        if (target == null || !_allowed(target)) {
          violations.add('${file.path}: ${target ?? literal.toSource()}');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason: 'reading a document touches nothing outside the program',
    );
  });
}
