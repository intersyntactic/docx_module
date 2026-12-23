import 'package:checked_json/checked_json.dart' show JsonValue;
import 'package:is_tool_expression_vocabulary/is_tool_expression_vocabulary.dart'
    show
        Expression,
        ListOf,
        ListValue,
        Literal,
        LiteralValue,
        ParameterName,
        ParameterReference,
        RecordKey,
        RecordOf,
        RecordValue,
        Value;

/// [json], as a wire encoder writes it, as an expression that answers it.
Expression constant(Object? json) =>
    _answering(Value.fromJson(JsonValue.parse(json)));

Expression _answering(Value value) => switch (value) {
  final LiteralValue literal => Literal(literal),
  ListValue(:final items) => ListOf(
    items: [for (final item in items) _answering(item)],
  ),
  RecordValue(:final entries) => RecordOf(
    entries: {
      for (final MapEntry(:key, :value) in entries.entries)
        key: _answering(value),
    },
  ),
};

/// [name], one of the tool's own fields, as a reference to the call's value.
Expression parameter(String name) =>
    ParameterReference(parameter: ParameterName.of(name));

/// [entries] as a record, each key spelled as written.
Expression record(Map<String, Expression> entries) => RecordOf(
  entries: {
    for (final MapEntry(:key, :value) in entries.entries)
      RecordKey.of(key): value,
  },
);
