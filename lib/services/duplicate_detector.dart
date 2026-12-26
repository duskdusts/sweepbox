import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Computes a 64-bit difference hash for each JPEG/PNG thumbnail.
///
/// Runs in a background isolate through [compute].  Invalid images produce
/// `-1` so the caller can ignore them.
List<int> computeDHashBatch(List<Uint8List> encodedImages) {
  final result = <int>[];
  for (final bytes in encodedImages) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        result.add(-1);
        continue;
      }
      final resized = img.copyResize(
        decoded,
        width: 9,
        height: 8,
        interpolation: img.Interpolation.average,
      );
      final values = <int>[];
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 9; x++) {
          final pixel = resized.getPixel(x, y);
          final luminance =
              (0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b).round();
          values.add(luminance);
        }
      }
      var hash = 0;
      var bit = 0;
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          final left = values[y * 9 + x];
          final right = values[y * 9 + x + 1];
          if (left > right) {
            hash |= 1 << bit;
          }
          bit++;
        }
      }
      result.add(hash);
    } catch (_) {
      result.add(-1);
    }
  }
  return result;
}

Future<List<int>> computeDHashBatchAsync(List<Uint8List> encodedImages) {
  return compute(computeDHashBatch, encodedImages);
}

List<List<String>> _groupDuplicateHashesIsolate(Map<String, Object?> args) {
  return groupDuplicateHashes(
    (args['orderedIds'] as List).cast<String>(),
    (args['hashes'] as Map).cast<String, int>(),
    threshold: args['threshold'] as int? ?? 9,
  );
}

/// Runs the clustering step in a background isolate so a large library never
/// blocks the UI isolate while the final groups are being computed.
Future<List<List<String>>> groupDuplicateHashesAsync(
  List<String> orderedIds,
  Map<String, int> hashes, {
  int threshold = 9,
}) {
  return compute(
    _groupDuplicateHashesIsolate,
    <String, Object?>{
      'orderedIds': orderedIds,
      'hashes': hashes,
      'threshold': threshold,
    },
  );
}

int hammingDistance(int a, int b) {
  var value = a ^ b;
  var count = 0;
  while (value != 0) {
    value &= value - 1;
    count++;
  }
  return count;
}

class _HashCluster {
  _HashCluster(this.representative, this.hash);

  final String representative;
  final int hash;
  final List<String> ids = <String>[];
}

/// Groups visually similar photos.
///
/// [hashes] maps an asset id to its 64-bit dHash.  Photos are compared in the
/// supplied order (normally newest first) and assigned to the first cluster
/// whose representative is within [threshold] bits.  Only groups with two or
/// more photos are returned, largest and most recent groups first.
List<List<String>> groupDuplicateHashes(
  List<String> orderedIds,
  Map<String, int> hashes, {
  int threshold = 9,
}) {
  final order = <String, int>{};
  for (var i = 0; i < orderedIds.length; i++) {
    order.putIfAbsent(orderedIds[i], () => i);
  }
  int orderOf(String id) => order[id] ?? orderedIds.length;

  final valid = <String, int>{};
  for (final id in orderedIds) {
    final hash = hashes[id];
    if (hash != null && hash != -1) valid[id] = hash;
  }

  final clusters = <_HashCluster>[];
  for (final entry in valid.entries) {
    _HashCluster? target;
    for (final cluster in clusters) {
      if (hammingDistance(cluster.hash, entry.value) <= threshold) {
        target = cluster;
        break;
      }
    }
    if (target == null) {
      target = _HashCluster(entry.key, entry.value);
      clusters.add(target);
    }
    target.ids.add(entry.key);
  }

  final groups = clusters
      .where((cluster) => cluster.ids.length > 1)
      .map((cluster) => List<String>.from(cluster.ids))
      .toList();

  int orderOfGroup(List<String> group) {
    var best = orderedIds.length;
    for (final id in group) {
      final index = orderOf(id);
      if (index < best) best = index;
    }
    return best;
  }

  groups.sort((a, b) {
    final length = b.length.compareTo(a.length);
    if (length != 0) return length;
    return orderOfGroup(a).compareTo(orderOfGroup(b));
  });
  for (final group in groups) {
    group.sort(
      (a, b) => orderOf(a).compareTo(orderOf(b)),
    );
  }
  return groups;
}
