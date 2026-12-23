import 'dart:convert';

import 'package:is_account_vocabulary/is_account_vocabulary.dart';
import 'package:is_action_vocabulary/is_action_vocabulary.dart';
import 'package:is_docx_tools/is_docx_tools.dart';
import 'package:is_tool_definition_vocabulary/is_tool_definition_vocabulary.dart';
import 'package:is_tool_expression_language/is_tool_expression_language.dart';
import 'package:is_web_address_vocabulary/is_web_address_vocabulary.dart';
import 'package:test/test.dart';

final graph = Origin.parse('https://graph.microsoft.com')!;

final account = Account.parse('ens-cam-docx-reader')!;

final place = DocumentPlace.of("in this folder's files")!;

const folderPath = '/v1.0/drives/b!drive_1/items/01FOLDER';

/// A Word document in the folder, as a Microsoft Graph path names one.
WordDocumentAddress addressAt(String template) => WordDocumentAddress.of(
  origin: graph,
  template: PathTemplate.parse(template)!,
  account: account,
)!;

/// What [tool] proposes for a call with [input], read as agent_loop reads
/// it: the call's arguments, the expression evaluated, and the result read
/// as an action. A string when any step refuses, saying which.
Object proposed(OneActionTool tool, Map<String, Object?> input) {
  final arguments = tool.argumentsFor(JsonObject.of(input));
  return switch (evaluate(tool.actionInput, arguments: arguments)) {
    Refused(:final reason) => 'refused by the expression: $reason',
    Evaluated(:final value) => switch (Action.read(
      JsonObject.of({'action': tool.action.value, 'input': value.toJson()}),
    )) {
      NotAnAction(:final why) => 'not an action: $why',
      final Action action => action,
    },
  };
}

/// [tool] written to JSON and read back as a makeup reader reads it, under
/// a check that refuses every proposal and fails the test if it is asked.
OneActionTool? readBack(OneActionTool tool) => OneActionTool.parse(
  VouchedJsonValue.notWrittenBySender(
    JsonObject.decode(jsonEncode(tool.toJson())),
  ),
  check: ProposalCheck((_, _) => fail('the check was asked')),
);

/// Names Graph would read as a separator, a step up, or a way out of the
/// folder, each of which must be refused before any request is made.
const hostileNames = [
  '..',
  '.',
  'a/b',
  r'a\b',
  'a:b',
  'a%2Fb',
  'a%5Cb',
  'a%252Fb',
  'a∕b',
  'a／b',
  'a\u0000b',
  'a﻿b',
];
