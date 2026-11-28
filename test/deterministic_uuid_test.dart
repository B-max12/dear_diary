import 'package:flutter_test/flutter_test.dart';

import 'package:dear_diary/core/utils/deterministic_uuid.dart';

void main() {
  test('generates valid v3 UUID strings', () {
    final uuid = DeterministicUuid.v3('category', 'user-1/Personal');
    expect(
      uuid,
      matches(RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-3[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
    );
  });

  test('same input always produces the same id (cross-device stable)',
      () {
    final a = DeterministicUuid.v3('category', 'user-1/Personal');
    final b = DeterministicUuid.v3('category', 'user-1/Personal');
    expect(a, b);
  });

  test('different users produce different ids', () {
    final a = DeterministicUuid.v3('category', 'user-1/Personal');
    final b = DeterministicUuid.v3('category', 'user-2/Personal');
    expect(a, isNot(b));
  });

  test('different names produce different ids', () {
    final a = DeterministicUuid.v3('category', 'user-1/Personal');
    final b = DeterministicUuid.v3('category', 'user-1/Work');
    expect(a, isNot(b));
  });
}
