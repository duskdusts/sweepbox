import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sweepbox/services/duplicate_detector.dart';

void main() {
  test('hamming distance counts differing bits', () {
    expect(hammingDistance(0, 0), 0);
    expect(hammingDistance(0, 1), 1);
    expect(hammingDistance(0xFF, 0xFE), 1);
    expect(hammingDistance(0, 0xFF), 8);
    expect(hammingDistance(-1, 0), 64);
  });

  test('groups visually similar hashes in queue order', () {
    final groups = groupDuplicateHashes(
      <String>['a', 'b', 'c', 'd', 'e'],
      <String, int>{
        'a': 0,
        'b': 1,
        'c': 0xFF,
        'd': 0xFE,
        'e': 0x0F0F0F0F,
      },
      threshold: 3,
    );
    expect(groups, <List<String>>[
      <String>['a', 'b'],
      <String>['c', 'd'],
    ]);
  });

  test('sorts bigger groups first and skips invalid images', () {
    final groups = groupDuplicateHashes(
      <String>['a', 'b', 'c', 'd', 'bad'],
      <String, int>{
        'a': 0,
        'b': 0xFF,
        'c': 0,
        'd': 0xFF,
        'bad': -1,
      },
      threshold: 2,
    );
    expect(groups, <List<String>>[
      <String>['a', 'c'],
      <String>['b', 'd'],
    ]);
    expect(groups.expand((g) => g), isNot(contains('bad')));
  });

  test('invalid image bytes do not crash the hash batch', () {
    final hashes = computeDHashBatch(<Uint8List>[
      Uint8List.fromList(<int>[1, 2, 3, 4]),
    ]);
    expect(hashes, <int>[-1]);
  });

  test('async grouping runs in an isolate and keeps the same result', () async {
    final groups = await groupDuplicateHashesAsync(
      <String>['a', 'b', 'c', 'd'],
      <String, int>{'a': 0, 'b': 1, 'c': 0xFF, 'd': 0xFE},
      threshold: 3,
    );
    expect(groups, <List<String>>[
      <String>['a', 'b'],
      <String>['c', 'd'],
    ]);
  });
}
