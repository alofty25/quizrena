import 'dart:math';

final Random _random = Random.secure();

/// A random version 4 UUID, e.g. `3f2b8c1e-5d4a-4e6f-9a7b-0c1d2e3f4a5b`.
///
/// Used for rows that are uploaded: two phones never make the same id, so
/// one player's score cannot replace another's.
String newUuid() {
  final List<int> bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1

  final String hex = bytes
      .map((int byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
