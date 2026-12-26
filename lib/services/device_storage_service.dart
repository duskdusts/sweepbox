import 'package:flutter/services.dart';

class DeviceStorageInfo {
  const DeviceStorageInfo({required this.freeBytes, required this.totalBytes});

  final int freeBytes;
  final int totalBytes;
}

/// Reads storage pressure from the tiny Android bridge in MainActivity.
///
/// Returns `null` on any unsupported platform or in widget tests.
Future<DeviceStorageInfo?> loadDeviceStorageInfo() async {
  const channel = MethodChannel('co.mixproject.sweepbox/storage');
  try {
    final result = await channel.invokeMapMethod<String, dynamic>(
      'getStorageInfo',
    );
    if (result == null) return null;
    final free = result['freeBytes'];
    final total = result['totalBytes'];
    if (free is! int || total is! int) return null;
    return DeviceStorageInfo(freeBytes: free, totalBytes: total);
  } catch (_) {
    return null;
  }
}
