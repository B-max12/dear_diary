import 'ai_errors.dart';

/// Lightweight structured JSON validator and type extractor for AI responses.
abstract final class JsonValidator {
  /// Extracts a non-empty string or throws [AIValidationError].
  static String requireString(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is String && val.trim().isNotEmpty) {
      return val.trim();
    }
    throw AIValidationError(
      'Field "$key" is required and must be a non-empty string',
      schema: schemaName,
      rawJson: json,
    );
  }

  /// Extracts an optional string, returning null if missing or empty.
  static String? optionalString(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val == null) return null;
    final str = val.toString().trim();
    return str.isEmpty ? null : str;
  }

  /// Extracts a list of strings. Missing or non-list values throw [AIValidationError].
  static List<String> requireStringList(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is List) {
      return val
          .where((e) => e != null)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    throw AIValidationError(
      'Field "$key" is required and must be a list of strings',
      schema: schemaName,
      rawJson: json,
    );
  }

  /// Extracts a list of strings or returns empty list if missing.
  static List<String> optionalStringList(Map<String, dynamic> json, String key) {
    final val = json[key];
    if (val is List) {
      return val
          .where((e) => e != null)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  /// Extracts an integer or parses from string/num.
  static int requireInt(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is String) {
      final parsed = int.tryParse(val.trim());
      if (parsed != null) return parsed;
    }
    throw AIValidationError(
      'Field "$key" is required and must be an integer',
      schema: schemaName,
      rawJson: json,
    );
  }

  /// Extracts a double or parses from string/num.
  static double requireDouble(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is double) return val;
    if (val is num) return val.toDouble();
    if (val is String) {
      final parsed = double.tryParse(val.trim());
      if (parsed != null) return parsed;
    }
    throw AIValidationError(
      'Field "$key" is required and must be a numeric value',
      schema: schemaName,
      rawJson: json,
    );
  }

  /// Extracts a boolean or parses from string.
  static bool requireBool(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is bool) return val;
    if (val is String) {
      final lower = val.trim().toLowerCase();
      if (lower == 'true') return true;
      if (lower == 'false') return false;
    }
    throw AIValidationError(
      'Field "$key" is required and must be a boolean',
      schema: schemaName,
      rawJson: json,
    );
  }

  /// Extracts a map/sub-object.
  static Map<String, dynamic> requireMap(
    Map<String, dynamic> json,
    String key, {
    String? schemaName,
  }) {
    final val = json[key];
    if (val is Map<String, dynamic>) return val;
    if (val is Map) {
      return val.map((k, v) => MapEntry(k.toString(), v));
    }
    throw AIValidationError(
      'Field "$key" is required and must be a JSON object',
      schema: schemaName,
      rawJson: json,
    );
  }
}
