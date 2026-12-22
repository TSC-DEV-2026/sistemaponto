import 'package:flutter_test/flutter_test.dart';
import 'package:sistemaponto/features/auth/data/deep_links.dart';

void main() {
  test('mapeia deep link de reset com token', () {
    final uri = Uri.parse('sistemaponto://app/reset-password?token=abc123');
    expect(DeepLinks.mapUri(uri), '/reset-password?token=abc123');
  });

  test('ignora deep link de outra rota', () {
    final uri = Uri.parse('sistemaponto://app/login');
    expect(DeepLinks.mapUri(uri), isNull);
  });
}
