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

  /// The address, or null unless [template]'s only hole is [hole], at the
  /// start of its segment, and the rest of that segment is `.docx` with
  /// nothing after it in the path, or `.docx:` where a path syntax goes on
  /// after an item's name. So the file a name gives is always the model's
  /// name and `.docx`.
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
  final segments = template.value.split('?').first.split('/');
  final at = segments.indexWhere((s) => s.startsWith(opening));
  if (at < 0) return false;
  final after = segments[at].substring(opening.length);
  final last = at == segments.length - 1;
  return (_endsTheFileName.contains(after) && last) ||
      _endsTheItemName.contains(after);
}

/// What may follow the hole when its segment is the path's last: the
/// file's whole name is the model's name and `.docx`.
const _endsTheFileName = {'.docx'};

/// What may follow the hole where a path syntax goes on after an item's
/// name, as in `…:/{name}.docx:/content`.
const _endsTheItemName = {'.docx:'};
