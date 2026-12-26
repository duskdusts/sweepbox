import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:sweepbox/models.dart';
import 'package:sweepbox/services/gallery_service.dart';
import 'package:sweepbox/services/key_value_store.dart';
import 'package:sweepbox/state/app_controller.dart';

const List<int> _transparentPngBytes = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

final Uint8List transparentPng = Uint8List.fromList(_transparentPngBytes);

class MoveCall {
  const MoveCall(this.targetPath, this.ids);

  final String targetPath;
  final List<String> ids;
}

/// An in-memory gallery that mirrors what MediaStore would show after edits.
class FakeGalleryService implements GalleryService {
  FakeGalleryService({
    List<GalleryAsset>? assets,
    List<DeviceAlbum>? albums,
    this.permission = MediaPermission.authorized,
    this.requestPermissionResult,
  })  : assets = List<GalleryAsset>.from(assets ?? const <GalleryAsset>[]),
        albums = List<DeviceAlbum>.from(albums ?? const <DeviceAlbum>[]);

  List<GalleryAsset> assets;
  List<DeviceAlbum> albums;
  MediaPermission permission;
  MediaPermission? requestPermissionResult;

  bool moveSucceeds = true;
  bool deleteSucceeds = true;
  bool favoriteSucceeds = true;
  Object? loadError;

  int loadCount = 0;
  int openSettingsCount = 0;
  int presentLimitedCount = 0;
  VoidCallback? onPresentLimited;
  final List<MoveCall> moveCalls = <MoveCall>[];
  final List<List<String>> deleteCalls = <List<String>>[];
  final List<Map<String, Object?>> favoriteCalls = <Map<String, Object?>>[];
  final Map<String, Uint8List> thumbnails = <String, Uint8List>{};
  final Map<String, int> thumbnailRequests = <String, int>{};
  final Map<String, int> sizes = <String, int>{};

  @override
  Future<MediaPermission> requestPermission() async {
    final result = requestPermissionResult ?? permission;
    permission = result;
    return result;
  }

  @override
  Future<MediaPermission> currentPermission() async => permission;

  @override
  Future<LibrarySnapshot> loadLibrary() async {
    if (loadError != null) {
      throw loadError!;
    }
    loadCount++;
    return LibrarySnapshot(
      assets: List<GalleryAsset>.from(assets),
      albums: List<DeviceAlbum>.from(albums),
    );
  }

  @override
  ImageProvider imageProvider(
    GalleryAsset asset, {
    required bool original,
    int thumbnailSize = 320,
  }) {
    return MemoryImage(transparentPng);
  }

  @override
  Future<Uint8List?> thumbnailBytes(GalleryAsset asset, {int size = 64}) async {
    thumbnailRequests[asset.id] = (thumbnailRequests[asset.id] ?? 0) + 1;
    return thumbnails[asset.id];
  }

  @override
  Future<int?> fileSize(GalleryAsset asset) async => sizes[asset.id];

  @override
  Future<String?> filePath(GalleryAsset asset) async => null;

  @override
  Future<bool> moveAssetsToPath(
    List<GalleryAsset> assets,
    String targetPath,
  ) async {
    moveCalls.add(
      MoveCall(targetPath, assets.map((asset) => asset.id).toList()),
    );
    if (!moveSucceeds) return false;
    final normalized = normalizeRelativePath(targetPath);
    final ids = assets.map((asset) => asset.id).toSet();
    this.assets = this
        .assets
        .map(
          (asset) => ids.contains(asset.id)
              ? asset.copyWith(relativePath: normalized)
              : asset,
        )
        .toList();
    return true;
  }

  @override
  Future<List<String>> deleteAssets(List<String> ids) async {
    deleteCalls.add(List<String>.from(ids));
    if (!deleteSucceeds) return const <String>[];
    final deleted = assets
        .where((asset) => ids.contains(asset.id))
        .map((asset) => asset.id)
        .toList(growable: false);
    assets.removeWhere((asset) => ids.contains(asset.id));
    return deleted;
  }

  @override
  Future<bool> setFavorite(GalleryAsset asset, bool favorite) async {
    favoriteCalls.add(<String, Object?>{
      'id': asset.id,
      'favorite': favorite,
    });
    if (!favoriteSucceeds) return false;
    assets = assets
        .map(
          (item) => item.id == asset.id
              ? item.copyWith(systemFavorite: favorite)
              : item,
        )
        .toList();
    return true;
  }

  @override
  Future<void> openSettings() async {
    openSettingsCount++;
  }

  @override
  Future<void> presentLimited() async {
    presentLimitedCount++;
    onPresentLimited?.call();
  }
}

final DateTime testNow = DateTime(2026, 5, 15, 10, 30);

GalleryAsset sampleAsset(
  String id, {
  String? title,
  DateTime? createdAt,
  String? relativePath = 'DCIM/Camera/',
  MediaType type = MediaType.image,
  int durationSeconds = 0,
  bool systemFavorite = false,
  int width = 4032,
  int height = 3024,
}) {
  return GalleryAsset(
    id: id,
    title: title ?? '$id.jpg',
    type: type,
    width: width,
    height: height,
    duration: Duration(seconds: durationSeconds),
    createdAt: createdAt ??
        testNow.subtract(
          Duration(
            hours: int.parse('${id.replaceAll(RegExp(r'[^0-9]'), '')}1'),
          ),
        ),
    relativePath: relativePath,
    mimeType: type == MediaType.video ? 'video/mp4' : 'image/jpeg',
    systemFavorite: systemFavorite,
  );
}

List<GalleryAsset> sampleLibrary() {
  return <GalleryAsset>[
    sampleAsset(
      'a1',
      title: 'IMG_0001.jpg',
      createdAt: testNow.subtract(const Duration(hours: 1)),
    ),
    sampleAsset(
      'a2',
      title: 'IMG_0002.jpg',
      createdAt: testNow.subtract(const Duration(hours: 2)),
      relativePath: 'Pictures/Screenshots/',
    ),
    sampleAsset(
      'a3',
      title: 'IMG_0003.jpg',
      createdAt: testNow.subtract(const Duration(days: 3)),
      systemFavorite: true,
    ),
    sampleAsset(
      'a4',
      title: 'VID_0004.mp4',
      createdAt: testNow.subtract(const Duration(days: 5)),
      relativePath: 'DCIM/Camera/',
      type: MediaType.video,
      durationSeconds: 95,
    ),
    sampleAsset(
      'a5',
      title: 'IMG_0005.jpg',
      createdAt: DateTime(2024, 5, 15, 12),
      relativePath: 'Pictures/OnThisDay/',
    ),
  ];
}

Future<MemoryKeyValueStore> seededStore({
  bool onboardingDone = true,
  Map<String, Object?> extra = const <String, Object?>{},
}) async {
  final store = MemoryKeyValueStore();
  await store.setString(
    kAppStateKey,
    jsonEncode(<String, Object?>{
      'onboardingDone': onboardingDone,
      ...extra,
    }),
  );
  return store;
}

Future<AppController> buildController({
  required FakeGalleryService gallery,
  MemoryKeyValueStore? store,
  DateTime Function()? now,
  bool onboardingDone = true,
  Map<String, Object?> extra = const <String, Object?>{},
}) async {
  final seeded =
      store ?? await seededStore(onboardingDone: onboardingDone, extra: extra);
  final controller = AppController(
    gallery: gallery,
    store: seeded,
    now: now ?? () => testNow,
  );
  await controller.initialize();
  return controller;
}

List<String> idsOf(Iterable<GalleryAsset> assets) =>
    assets.map((asset) => asset.id).toList(growable: false);
