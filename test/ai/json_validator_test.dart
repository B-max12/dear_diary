import 'package:flutter_test/flutter_test.dart';
import 'package:dear_diary/services/ai/core/ai_errors.dart';
import 'package:dear_diary/services/ai/core/json_validator.dart';

void main() {
  group('JsonValidator Tests', () {
    test('requireString returns trimmed string or throws AIValidationError', () {
      expect(JsonValidator.requireString({'name': '  test  '}, 'name'), equals('test'));
      expect(() => JsonValidator.requireString({'name': '   '}, 'name'), throwsA(isA<AIValidationError>()));
      expect(() => JsonValidator.requireString({}, 'name'), throwsA(isA<AIValidationError>()));
      expect(() => JsonValidator.requireString({'name': 123}, 'name'), throwsA(isA<AIValidationError>()));
    });

    test('optionalString returns null for missing or empty string', () {
      expect(JsonValidator.optionalString({'name': '  test  '}, 'name'), equals('test'));
      expect(JsonValidator.optionalString({'name': '   '}, 'name'), isNull);
      expect(JsonValidator.optionalString({}, 'name'), isNull);
    });

    test('requireStringList extracts valid strings and filters empty', () {
      final json = {
        'items': ['one', 'two', '   ', null, 'three']
      };
      expect(JsonValidator.requireStringList(json, 'items'), equals(['one', 'two', 'three']));
      expect(() => JsonValidator.requireStringList({}, 'items'), throwsA(isA<AIValidationError>()));
      expect(() => JsonValidator.requireStringList({'items': 'not a list'}, 'items'), throwsA(isA<AIValidationError>()));
    });

    test('optionalStringList returns empty list when missing', () {
      expect(JsonValidator.optionalStringList({}, 'missing'), isEmpty);
      expect(JsonValidator.optionalStringList({'items': ['a', 'b']}, 'items'), equals(['a', 'b']));
    });

    test('requireInt coerces from int, double, or numeric string', () {
      expect(JsonValidator.requireInt({'val': 42}, 'val'), equals(42));
      expect(JsonValidator.requireInt({'val': 42.9}, 'val'), equals(42));
      expect(JsonValidator.requireInt({'val': ' 100 '}, 'val'), equals(100));
      expect(() => JsonValidator.requireInt({'val': 'abc'}, 'val'), throwsA(isA<AIValidationError>()));
    });

    test('requireDouble coerces numeric types', () {
      expect(JsonValidator.requireDouble({'val': 3.14}, 'val'), equals(3.14));
      expect(JsonValidator.requireDouble({'val': 5}, 'val'), equals(5.0));
      expect(JsonValidator.requireDouble({'val': ' 2.5 '}, 'val'), equals(2.5));
    });

    test('requireBool coerces boolean and string representations', () {
      expect(JsonValidator.requireBool({'val': true}, 'val'), isTrue);
      expect(JsonValidator.requireBool({'val': false}, 'val'), isFalse);
      expect(JsonValidator.requireBool({'val': 'TRUE'}, 'val'), isTrue);
      expect(JsonValidator.requireBool({'val': 'false'}, 'val'), isFalse);
      expect(() => JsonValidator.requireBool({'val': 'maybe'}, 'val'), throwsA(isA<AIValidationError>()));
    });

    test('requireMap coerces valid maps', () {
      expect(JsonValidator.requireMap({'data': {'key': 'val'}}, 'data'), equals({'key': 'val'}));
      expect(() => JsonValidator.requireMap({'data': 'string'}, 'data'), throwsA(isA<AIValidationError>()));
    });
  });
}
