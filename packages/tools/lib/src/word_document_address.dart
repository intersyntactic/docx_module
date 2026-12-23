import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';

/// Where a Word document is found by its name: a [template] at [origin]
/// whose one hole, `name`, sits right before `.docx`, requested as
/// [account].
final class WordDocumentAddress {
  const WordDocumentAddress._(this.origin, this.template, this.account);

  /// The address, or null unless [template]'s only hole is `name` and the
  /// path segment holding it ends with `{name}.docx`, or with
  /// `{name}.docx:` as a Microsoft Graph path does, so that only a Word
  /// document can be named.
  static WordDocumentAddress? of({
    required Origin origin,
    required PathTemplate template,
    required Account account,
  }) => _namesOnlyWordDocuments(template)
      ? WordDocumentAddress._(origin, template, account)
      : null;

  /// The name of the template's one hole.
  static const hole = 'name';

  final Origin origin;
  final PathTemplate template;
  final Account account;
}

bool _namesOnlyWordDocuments(PathTemplate template) {
  if (template.holes.length != 1 ||
      !template.holes.contains(WordDocumentAddress.hole)) {
    return false;
  }
  final path = template.value.split('?').first;
  const opening = '{${WordDocumentAddress.hole}}';
  for (final segment in path.split('/')) {
    final at = segment.indexOf(opening);
    if (at < 0) continue;
    final after = segment.substring(at + opening.length);
    return _docxEndings.contains(after);
  }
  return false;
}

/// What may follow the hole in its segment: `.docx`, and `.docx:` where a
/// Microsoft Graph path goes on after the item's name.
const _docxEndings = {'.docx', '.docx:'};
