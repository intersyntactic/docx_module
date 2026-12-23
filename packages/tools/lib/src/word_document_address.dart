import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    show ParameterName;
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';

/// Where a Word document is found by its name: a [template] at [origin]
/// whose one hole, [hole], comes right before the `.docx` that ends a file
/// name, requested as [account]. Which paths a request may reach is its
/// grant's to say, not this.
final class WordDocumentAddress {
  const WordDocumentAddress._(this.origin, this.template, this.account);

  /// The address, or null unless [template]'s only hole is [hole] and the
  /// rest of its segment is `.docx`, or `.docx:` where a path syntax goes
  /// on after a name, so a name the model gives is always a `.docx`
  /// file's.
  static WordDocumentAddress? of({
    required Origin origin,
    required PathTemplate template,
    required Account account,
  }) => _holeNamesDocxFile(template)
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
}

bool _holeNamesDocxFile(PathTemplate template) {
  if (template.holes.length != 1 ||
      !template.holes.contains(WordDocumentAddress.holeName)) {
    return false;
  }
  final opening = '{${WordDocumentAddress.holeName}}';
  for (final segment in template.value.split('?').first.split('/')) {
    final at = segment.indexOf(opening);
    if (at < 0) continue;
    return _afterTheHole.contains(segment.substring(at + opening.length));
  }
  return false;
}

/// What may follow the hole in its segment.
const _afterTheHole = {'.docx', '.docx:'};
