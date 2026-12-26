import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../models.dart';
import 'gallery_service.dart';
import 'native_media_bridge.dart';

/// Production implementation backed by Android MediaStore through photo_manager.
class PhotoManagerGalleryService implements GalleryService {
  PhotoManagerGalleryService({NativeMediaBridge? nativeBridge})
      : _nativeBridge = nativeBridge ?? const NativeMediaBridge();

  final NativeMediaBridge _nativeBridge;

  static const PermissionRequestOption _permissionOption = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.common,
      mediaLocation: false,
    ),
  );

  static final Uint8List _transparentPng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  static MediaPermission _mapPermission(PermissionState state) {
    return switch (state) {
      PermissionState.notDetermined => MediaPermission.notDetermined,
      PermissionState.denied => MediaPermission.denied,
      PermissionState.restricted => MediaPermission.restricted,
      PermissionState.limited => MediaPermission.limited,
      PermissionState.authorized => MediaPermission.authorized,
    };
  }

  @override
  Future<MediaPermission> requestPermission() async {
    try {
      final state = await PhotoManager.requestPermissionExtend(
        requestOption: _permissionOption,
      );
      return _mapPermission(state);
    } catch (_) {
      return MediaPermission.denied;
    }
  }

  @override
  Future<MediaPermission> currentPermission() async {
    try {
      final state = await PhotoManager.getPermissionState(
        requestOption: _permissionOption,
      );
      return _mapPermission(state);
    } catch (_) {
      return MediaPermission.notDetermined;
    }
  }

  GalleryAsset? _convert(AssetEntity entity) {
    final type = switch (entity.type) {
      AssetType.image => MediaType.image,
      AssetType.video => MediaType.video,
      _ => MediaType.other,
    };
    if (type == MediaType.other) return null;
    return GalleryAsset(
      id: entity.id,
      title: entity.title,
      type: type,
      width: entity.width,
      height: entity.height,
      duration: Duration(seconds: entity.duration),
      createdAt: entity.createDateTime,
      modifiedAt: entity.modifiedDateTime,
      relativePath: entity.relativePath,
      mimeType: entity.mimeType,
      systemFavorite: entity.isFavorite,
      systemTrashed: false,
      native: entity,
    );
  }

  GalleryAsset? _convertNative(Map<String, dynamic> record) {
    final typeValue = (record['type'] as num?)?.toInt() ?? 0;
    if (typeValue != AssetType.image.index &&
        typeValue != AssetType.video.index) {
      return null;
    }
    final idValue = record['id'];
    final id = idValue is String ? idValue : idValue?.toString();
    if (id == null || id.isEmpty) return null;
    final title = record['title'] as String?;
    final created = (record['created'] as num?)?.toInt() ?? 0;
    final modified = (record['modified'] as num?)?.toInt() ?? 0;
    final entity = AssetEntity(
      id: id,
      typeInt: typeValue,
      width: (record['width'] as num?)?.toInt() ?? 0,
      height: (record['height'] as num?)?.toInt() ?? 0,
      duration: (record['duration'] as num?)?.toInt() ?? 0,
      title: title,
      createDateSecond: created,
      modifiedDateSecond: modified,
      relativePath: record['relativePath'] as String?,
      mimeType: record['mimeType'] as String?,
      isFavorite: record['favorite'] == true,
    );
    return _convert(entity);
  }

  Future<List<GalleryAsset>> _loadAssets(RequestType type) async {
    final rootPaths = await PhotoManager.getAssetPathList(
      onlyAll: true,
      type: type,
    );
    if (rootPaths.isEmpty) return const <GalleryAsset>[];
    final allPath = rootPaths.first;
    final count = await allPath.assetCountAsync;
    if (count <= 0) return const <GalleryAsset>[];

    final result = <GalleryAsset>[];
    const pageSize = 400;
    for (var start = 0; start < count; start += pageSize) {
      final end = math.min(start + pageSize, count);
      final entities = await allPath.getAssetListRange(start: start, end: end);
      if (entities.isEmpty) break;
      for (final entity in entities) {
        final asset = _convert(entity);
        if (asset != null) result.add(asset);
      }
      if (entities.length < end - start) break;
    }
    return result;
  }

  /// Builds album rows from the already-loaded assets.
  ///
  /// This deliberately avoids a second MediaStore folder query: on some
  /// Android/OEM combinations that extra query can fail or return incomplete
  /// data even when the asset query itself works. Grouping by the
  /// `relativePath` already present on each asset keeps albums usable in that
  /// situation.
  List<DeviceAlbum> _deviceAlbumsFromAssets(List<GalleryAsset> assets) {
    final byPath = <String, List<GalleryAsset>>{};
    for (final asset in assets) {
      final path = asset.albumPath;
      if (path.isEmpty) continue;
      byPath.putIfAbsent(path, () => <GalleryAsset>[]).add(asset);
    }
    final albums = <DeviceAlbum>[];
    for (final entry in byPath.entries) {
      final normalized = entry.key;
      var name = normalized.endsWith('/')
          ? normalized.substring(0, normalized.length - 1)
          : normalized;
      final slash = name.lastIndexOf('/');
      if (slash >= 0) name = name.substring(slash + 1);
      if (name.isEmpty) name = normalized;
      albums.add(
        DeviceAlbum(
          id: normalized,
          name: name,
          relativePath: normalized,
          count: entry.value.length,
          cover: entry.value.first,
        ),
      );
    }
    albums.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return albums;
  }

  @override
  Future<LibrarySnapshot> loadLibrary() async {
    final native = await _nativeBridge.queryAll();
    if (native.records != null) {
      final assets = <GalleryAsset>[];
      for (final record in native.records!) {
        final asset = _convertNative(record);
        if (asset != null) assets.add(asset);
      }
      assets.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      debugPrint(
        '[SweepBox] loaded ${assets.length} media records from native MediaStore',
      );
      return LibrarySnapshot(
        assets: assets,
        albums: _deviceAlbumsFromAssets(assets),
      );
    }

    // Fallback path: some builds may not have the native bridge yet (for
    // example an emulator/test host). Keep photo_manager as a safety net.
    const attempts = <RequestType>[
      RequestType.common,
      RequestType.image,
      RequestType.video,
    ];
    Object? firstError = native.error;
    StackTrace? firstStack;
    var assets = <GalleryAsset>[];
    for (var i = 0; i < attempts.length; i++) {
      final type = attempts[i];
      try {
        final loaded = await _loadAssets(type).timeout(
          const Duration(seconds: 10),
        );
        if (loaded.isNotEmpty) {
          assets = loaded;
          debugPrint(
            '[SweepBox] library loaded via photo_manager fallback #$i '
            '(type=${type.value})',
          );
          break;
        }
      } catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
        debugPrint('[SweepBox] photo_manager fallback #$i failed: $error');
      }
    }
    if (assets.isEmpty && firstError != null) {
      Error.throwWithStackTrace(
        firstError,
        firstStack ?? StackTrace.current,
      );
    }
    assets.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return LibrarySnapshot(
      assets: assets,
      albums: _deviceAlbumsFromAssets(assets),
    );
  }

  AssetEntity? _entity(GalleryAsset asset) => asset.native as AssetEntity?;

  @override
  ImageProvider imageProvider(
    GalleryAsset asset, {
    required bool original,
    int thumbnailSize = 320,
  }) {
    final entity = _entity(asset);
    if (entity == null) {
      return MemoryImage(_transparentPng);
    }
    return AssetEntityImageProvider(
      entity,
      isOriginal: original,
      thumbnailSize: original
          ? null
          : ThumbnailSize.square(math.max(1, thumbnailSize)),
    );
  }

  @override
  Future<Uint8List?> thumbnailBytes(GalleryAsset asset, {int size = 64}) async {
    try {
      return await _entity(asset)?.thumbnailDataWithSize(
        ThumbnailSize.square(size),
        quality: 85,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> fileSize(GalleryAsset asset) async {
    try {
      final file = await _entity(asset)?.originFile;
      return await file?.length();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> filePath(GalleryAsset asset) async {
    try {
      final file = await _entity(asset)?.file;
      return file?.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> moveAssetsToPath(
    List<GalleryAsset> assets,
    String targetPath,
  ) async {
    if (assets.isEmpty) return true;
    final entities = assets
        .map(_entity)
        .whereType<AssetEntity>()
        .toList(growable: false);
    if (entities.length != assets.length) return false;
    final cleanPath = targetPath.replaceAll(RegExp(r'/+$'), '');
    try {
      return await PhotoManager.editor.android.moveAssetsToPath(
        entities: entities,
        targetPath: cleanPath,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<String>> deleteAssets(List<String> ids) async {
    if (ids.isEmpty) return const <String>[];
    try {
      return await PhotoManager.editor.deleteWithIds(ids);
    } catch (_) {
      return const <String>[];
    }
  }

  @override
  Future<bool> setFavorite(GalleryAsset asset, bool favorite) async {
    final entity = _entity(asset);
    if (entity == null) return false;
    try {
      await PhotoManager.editor.android.favoriteAsset(
        entity: entity,
        favorite: favorite,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await PhotoManager.openSetting();
    } catch (_) {
      // The access gate can still be dismissed by the user.
    }
  }

  @override
  Future<void> presentLimited() async {
    try {
      await PhotoManager.presentLimited(type: RequestType.common);
    } catch (error) {
      debugPrint('[SweepBox] presentLimited failed: $error');
      await openSettings();
    }
  }
}
