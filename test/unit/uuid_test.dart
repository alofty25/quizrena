import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/utils/uuid.dart';

void main() {
  test('has the version 4 UUID format', () {
    final RegExp format = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    for (int i = 0; i < 100; i++) {
      expect(newUuid(), matches(format));
    }
  });

  test('does not repeat', () {
    final Set<String> ids = {for (int i = 0; i < 1000; i++) newUuid()};
    expect(ids, hasLength(1000));
  });
}
