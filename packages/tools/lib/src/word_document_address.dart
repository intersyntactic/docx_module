import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    show ParameterName;
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';

/// Where a Word document is found by its name: a [template] at [origin]
/// whose one hole, [hole], ends the path at `.docx`, requested as
/// [account].
final class WordDocumentAddress {
  const WordDocumentAddress._(this.origin, this.template, this.account);

  /// The address, or null unless [template]'s only hole is [hole] and the
  /// path ends at the document: its last segment ends `{name}.docx`, or, as
  /// a Microsoft Graph path does, its last two are `…{name}.docx:` and
  /// `content`. So only a Word document can be named.
  static WordDocumentAddress? of({
    required Origin origin,
    required PathTemplate template,
    required Account account,
  }) => _endsAtWordDocument(template)
      ? WordDocumentAddress._(origin, template, account)
      : null;

  /// The name of the template's one hole, which is also the tools' input
  /// field.
  static const holeName = 'name';

  /// [holeName] as the parameter the tools' expressions fill it from.
  static final hole = ParameterName.of(holeName);

  final Origin origin;
  final PathTemplate template;
  final Account account;

  /// The query options [template] carries, each as written.
  Set<String> get queryOptions => switch (template.value.split('?')) {
    [_, final query] => query.split('&').toSet(),
    _ => const {},
  };
}

bool _endsAtWordDocument(PathTemplate template) {
  if (template.holes.length != 1 ||
      !template.holes.contains(WordDocumentAddress.holeName)) {
    return false;
  }
  final segments = template.value.split('?').first.split('/');
  final opening = '{${WordDocumentAddress.holeName}}';
  final at = segments.indexWhere((s) => s.contains(opening));
  if (at < 0) return false;
  final segment = segments[at];
  final after = segment.substring(segment.indexOf(opening) + opening.length);
  final rest = segments.sublist(at + 1);
  return switch (rest) {
    [] => _endsWithName.contains(after),
    [final next] =>
      _graphItemName.contains(after) && _graphContent.contains(next),
    _ => false,
  };
}

/// What may follow the hole when it ends the path.
const _endsWithName = {'.docx'};

/// What may follow the hole in a Microsoft Graph item path, `…:/{name}.docx:`,
/// and the one segment that may follow it, `content`.
const _graphItemName = {'.docx:'};
const _graphContent = {'content'};
