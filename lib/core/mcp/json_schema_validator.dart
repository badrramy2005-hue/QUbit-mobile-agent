/// Minimal JSON Schema validator for MCP tool arguments. Returns a list of
/// human-readable validation errors; an empty list means the value is valid.
List<String> validateJsonSchema(
  Map<String, dynamic>? schema,
  Object? value, {
  String path = 'arguments',
}) {
  if (schema == null || schema.isEmpty) return const [];
  final errors = <String>[];
  _validate(schema, value, path, errors, depth: 0);
  return errors;
}

void _validate(
  Map<String, dynamic> schema,
  Object? value,
  String path,
  List<String> errors, {
  required int depth,
}) {
  if (depth > 12) {
    errors.add('$path: schema nesting too deep');
    return;
  }
  final type = schema['type'];
  if (type is String) {
    switch (type) {
      case 'object':
        if (value is! Map) {
          errors.add('$path must be an object');
          return;
        }
        _validateObject(schema, value, path, errors, depth: depth);
      case 'array':
        if (value is! List) {
          errors.add('$path must be an array');
          return;
        }
        if (schema['items'] is Map) {
          final itemSchema = Map<String, dynamic>.from(
            schema['items'] as Map,
          );
          for (var i = 0; i < value.length; i++) {
            _validate(
              itemSchema,
              value[i],
              '$path[$i]',
              errors,
              depth: depth + 1,
            );
          }
        }
      case 'string':
        if (value is! String) {
          errors.add('$path must be a string');
          return;
        }
        final enumValues = schema['enum'];
        if (enumValues is List && !enumValues.contains(value)) {
          errors.add('$path must be one of the allowed values');
        }
        final minLength = schema['minLength'];
        if (minLength is int && value.length < minLength) {
          errors.add('$path must be at least $minLength characters');
        }
      case 'integer':
        if (value is! int) {
          errors.add('$path must be an integer');
          return;
        }
        _validateNumber(schema, value, path, errors);
      case 'number':
        if (value is! num) {
          errors.add('$path must be a number');
          return;
        }
        _validateNumber(schema, value, path, errors);
      case 'boolean':
        if (value is! bool) errors.add('$path must be a boolean');
      case 'null':
        if (value != null) errors.add('$path must be null');
    }
  }
  // Schemas without an explicit type still honour union types.
  final anyOf = schema['anyOf'];
  if (anyOf is List && anyOf.isNotEmpty) {
    final matched = anyOf.any((candidate) {
      if (candidate is! Map) return false;
      final sub = <String>[];
      _validate(
        Map<String, dynamic>.from(candidate),
        value,
        path,
        sub,
        depth: depth + 1,
      );
      return sub.isEmpty;
    });
    if (!matched) errors.add('$path does not match any allowed schema');
  }
  final oneOf = schema['oneOf'];
  if (oneOf is List && oneOf.isNotEmpty) {
    var matches = 0;
    for (final candidate in oneOf) {
      if (candidate is! Map) continue;
      final sub = <String>[];
      _validate(
        Map<String, dynamic>.from(candidate),
        value,
        path,
        sub,
        depth: depth + 1,
      );
      if (sub.isEmpty) matches++;
    }
    if (matches != 1) errors.add('$path must match exactly one schema');
  }
  final enumValues = schema['enum'];
  if (type == null && enumValues is List && !enumValues.contains(value)) {
    errors.add('$path must be one of the allowed values');
  }
}

void _validateNumber(
  Map<String, dynamic> schema,
  num value,
  String path,
  List<String> errors,
) {
  final minimum = schema['minimum'];
  if (minimum is num && value < minimum) {
    errors.add('$path must be >= $minimum');
  }
  final maximum = schema['maximum'];
  if (maximum is num && value > maximum) {
    errors.add('$path must be <= $maximum');
  }
}

void _validateObject(
  Map<String, dynamic> schema,
  Map<dynamic, dynamic> value,
  String path,
  List<String> errors, {
  required int depth,
}) {
  final required = schema['required'];
  if (required is List) {
    for (final key in required) {
      if (key is String && !value.containsKey(key)) {
        errors.add('$path.$key is required');
      }
    }
  }
  final properties = schema['properties'];
  final propertySchemas = <String, Map<String, dynamic>>{};
  if (properties is Map) {
    for (final entry in properties.entries) {
      if (entry.value is Map) {
        propertySchemas[entry.key.toString()] = Map<String, dynamic>.from(
          entry.value as Map,
        );
      }
    }
  }
  final additional = schema['additionalProperties'];
  for (final entry in value.entries) {
    final key = entry.key.toString();
    final propertySchema = propertySchemas[key];
    if (propertySchema != null) {
      _validate(
        propertySchema,
        entry.value,
        '$path.$key',
        errors,
        depth: depth + 1,
      );
    } else if (additional == false) {
      errors.add('$path.$key is not allowed');
    } else if (additional is Map) {
      _validate(
        Map<String, dynamic>.from(additional),
        entry.value,
        '$path.$key',
        errors,
        depth: depth + 1,
      );
    }
  }
}
