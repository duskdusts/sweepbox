import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../models.dart';

enum MediaPermission { notDetermined, denied, restricted, limited, authorized }

extension MediaPermissionX on MediaPermission {
  bool get isGranted =>
      this == MediaPermission.authorized || this == MediaPermission.limited;

  bool get isLimited => this == MediaPermission.limited;
}

/// Everything the app needs from the device photo library.
///
/// Keeping this as an interface makes the complete organizing flow testable
/// without a real Android MediaStore.
abstract class GalleryService {
  Future<MediaPermission> requestPermission();

  Future<MediaPermission> currentPermission();

  /// Loads every image/video plus the real gallery folders.
  Future<LibrarySnapshot> loadLibrary();

  ImageProvider imageProvider(
    GalleryAsset asset, {
    required bool original,
    int thumbnailSize = 320,
  });

  /// A small JPEG thumbnail used for perceptual-hash duplicate detection.
  Future<Uint8List?> thumbnailBytes(GalleryAsset asset, {int size = 64});

  Future<int?> fileSize(GalleryAsset asset);

  /// A local file path suitable for sharing.
  Future<String?> filePath(GalleryAsset asset);

  /// Moves the original files into the folder [targetPath].
  ///
  /// Returns `false` if the user cancelled the system write prompt or the
  /// operation failed.  Android 11+ shows a single consent prompt per call.
  Future<bool> moveAssetsToPath(List<GalleryAsset> assets, String targetPath);

  /// Permanently deletes the given assets from the gallery.
  ///
  /// Returns the ids that were actually deleted.  On Android, the system
  /// confirmation dialog is handled by the platform plugin.
  Future<List<String>> deleteAssets(List<String> ids);

  Future<bool> setFavorite(GalleryAsset asset, bool favorite);

  Future<void> openSettings();

  /// Opens the Android 14+ "select more photos" / limited-access management UI.
  ///
  /// Falls back to [openSettings] when the platform does not support it.
  Future<void> presentLimited();
}
