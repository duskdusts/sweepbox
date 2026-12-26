import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

/// Result of the direct Android MediaStore query.
///
/// A successful query may legitimately return an empty list (for example when
/// the user granted access to no photos). A failure keeps the original error
/// so the caller can decide whether to fall back to photo_manager.
class NativeMediaQueryResult {
  const NativeMediaQueryResult.success(this.records) : error = null;

  const NativeMediaQueryResult.failure(this.error) : records = null;

  final List<Map<String, dynamic>>? records;
  final Object? error;
}

/// Direct MediaStore reader hosted by MainActivity.
///
/// SweepBox only needs images and videos. Reading them with a single native
/// query avoids depending on photo_manager's paginated path queries, which can
/// be slow on large libraries or fail on some Android/OEM combinations. The
/// photo_manager plugin is still used for thumbnails, full-size images and all
/// mutations.
class NativeMediaBridge {
  const NativeMediaBridge();

  static const MethodChannel _channel = MethodChannel(
    'co.mixproject.sweepbox/media',
  );

  Future<NativeMediaQueryResult> queryAll() async {
    try {
      final result = await _channel
          .invokeMapMethod<String, dynamic>('queryMedia')
          .timeout(const Duration(seconds: 25));
      final raw = result?['assets'];
      if (raw is! List) {
        return const NativeMediaQueryResult.failure(
          'MediaStore returned an unexpected payload',
        );
      }
      final records = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is Map) {
          records.add(Map<String, dynamic>.from(item));
        }
      }
      return NativeMediaQueryResult.success(records);
    } catch (error) {
      debugPrint('[SweepBox] native MediaStore query failed: $error');
      return NativeMediaQueryResult.failure(error);
    }
  }
}
