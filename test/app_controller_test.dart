import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sweepbox/models.dart';
import 'package:sweepbox/services/gallery_service.dart';
import 'package:sweepbox/state/app_controller.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unsorted queue respects favorites, managed albums and pending changes',
      () async {
    final gallery = FakeGalleryService(
      assets: <GalleryAsset>[
        ...sampleLibrary(),
        sampleAsset(
          'a6',
          title: 'IMG_0006.jpg',
          createdAt: testNow.subtract(const Duration(hours: 6)),
          relativePath: 'DCIM/Trips/',
        ),
      ],
      albums: <DeviceAlbum>[
        const DeviceAlbum(
          id: 'b1',
          name: 'Trips',
          relativePath: 'DCIM/Trips/',
          count: 1,
        ),
      ],
    );
    final controller = await buildController(gallery: gallery);

    expect(
      idsOf(controller.unsortedAssets),
      <String>['a1', 'a2', 'a6', 'a4', 'a5'],
    );
    expect(controller.unsortedAssets.any((a) => a.id == 'a3'), isFalse);

    final album = controller.importDeviceAlbum(gallery.albums.first);
    expect(album, isNotNull);
    expect(idsOf(controller.unsortedAssets), <String>['a1', 'a2', 'a4', 'a5']);
    expect(controller.assetsInAlbumCount(album!.id), 1);

    await controller.trashCurrent();
    expect(controller.pendingDeleteCount, 1);
    expect(idsOf(controller.unsortedAssets), <String>['a2', 'a4', 'a5']);

    await controller.undo();
    expect(controller.pendingDeleteCount, 0);
    expect(idsOf(controller.unsortedAssets), <String>['a1', 'a2', 'a4', 'a5']);
    expect(controller.currentAsset?.id, 'a1');

    await controller.favoriteCurrent();
    expect(controller.isFavorite(controller.assetById('a1')!), isTrue);
    expect(idsOf(controller.unsortedAssets), <String>['a2', 'a4', 'a5']);
    expect(controller.favoriteAssets.map((a) => a.id), contains('a1'));
    expect(gallery.favoriteCalls.last['id'], 'a1');
    expect(gallery.favoriteCalls.last['favorite'], true);
  });

  test('moving a photo to an album is applied through the gallery service',
      () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(name: 'Trips', linkToGallery: true);
    expect(album, isNotNull);
    expect(controller.unsortedCount, 4);

    await controller.moveCurrentToAlbum(album!.id);
    expect(controller.pendingMoveCount, 1);
    expect(controller.unsortedCount, 3);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a1']);

    await controller.undo();
    expect(controller.pendingMoveCount, 0);
    expect(controller.unsortedCount, 4);
    expect(controller.currentAsset?.id, 'a1');

    await controller.moveCurrentToAlbum(album.id);
    final result = await controller.applyPendingChanges();
    expect(result.finished, isTrue);
    expect(result.moved, 1);
    expect(result.deleted, 0);
    expect(controller.pendingMoveCount, 0);
    expect(gallery.moveCalls, hasLength(1));
    expect(gallery.moveCalls.single.ids, <String>['a1']);
    expect(gallery.moveCalls.single.targetPath, album.relativePath);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a1']);
    expect(controller.unsortedCount, 3);
    expect(controller.assetById('a1')!.albumPath, album.relativePath);
  });

  test('applying deletions removes files and keeps failed deletes pending',
      () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);

    await controller.trashCurrent();
    expect(controller.pendingDeleteCount, 1);
    final first = await controller.applyPendingChanges();
    expect(first.deleted, 1);
    expect(first.finished, isTrue);
    expect(gallery.deleteCalls.single, <String>['a1']);
    expect(controller.assetById('a1'), isNull);
    expect(controller.pendingDeleteCount, 0);

    gallery.deleteSucceeds = false;
    await controller.trashCurrent();
    expect(controller.pendingDeleteCount, 1);
    final failed = await controller.applyPendingChanges();
    expect(failed.deleted, 0);
    expect(failed.hadError, isTrue);
    expect(controller.pendingDeleteCount, 1);
    expect(controller.assetById('a2'), isNotNull);
    expect(idsOf(controller.unsortedAssets), isNot(contains('a2')));
  });

  test('discarding pending changes restores the unsorted queue', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(name: 'Trips', linkToGallery: true)!;

    await controller.trashCurrent();
    await controller.moveCurrentToAlbum(album.id);
    expect(controller.pendingChangeCount, 2);
    expect(controller.canUndo, isTrue);

    await controller.discardPendingChanges();
    expect(controller.pendingChangeCount, 0);
    expect(controller.canUndo, isFalse);
    expect(controller.unsortedCount, 4);
    expect(gallery.moveCalls, isEmpty);
    expect(gallery.deleteCalls, isEmpty);
  });

  test('smart tasks filter the unsorted queue', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);

    expect(idsOf(controller.queue), <String>['a1', 'a2', 'a4', 'a5']);
    controller.setTask(OrganizeTask.screenshots);
    expect(idsOf(controller.queue), <String>['a2']);
    controller.setTask(OrganizeTask.videos);
    expect(idsOf(controller.queue), <String>['a4']);
    controller.setTask(OrganizeTask.longVideos);
    expect(idsOf(controller.queue), <String>['a4']);
    controller.setTask(OrganizeTask.onThisDay);
    // a1/a2 happen to be taken today (May 15, 2026) as well.
    expect(idsOf(controller.queue), <String>['a1', 'a2', 'a5']);
    controller.setTask(OrganizeTask.recent);
    expect(idsOf(controller.queue), <String>['a1', 'a2', 'a4']);
    controller.setTask(OrganizeTask.month, month: DateTime(2024, 5));
    expect(idsOf(controller.queue), <String>['a5']);
    controller.setTask(
      OrganizeTask.folder,
      folderPath: 'Pictures/Screenshots/',
    );
    expect(idsOf(controller.queue), <String>['a2']);
    controller.setTask(OrganizeTask.unsorted);
    expect(idsOf(controller.queue), <String>['a1', 'a2', 'a4', 'a5']);
  });

  test('task picker summary counts smart views and reuses its snapshot',
      () async {
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      albums: const <DeviceAlbum>[
        DeviceAlbum(
          id: 'camera',
          name: 'Camera',
          relativePath: 'DCIM/Camera/',
          count: 2,
        ),
        DeviceAlbum(
          id: 'screens',
          name: 'Screenshots',
          relativePath: 'Pictures/Screenshots/',
          count: 1,
        ),
        DeviceAlbum(
          id: 'onthisday',
          name: 'OnThisDay',
          relativePath: 'Pictures/OnThisDay/',
          count: 1,
        ),
      ],
    );
    final controller = await buildController(gallery: gallery);
    final summary = controller.taskPickerSummary;
    expect(summary.unsortedCount, 4);
    expect(summary.recentCount, 3);
    expect(summary.onThisDayCount, 3);
    expect(summary.screenshotCount, 1);
    expect(summary.videoCount, 1);
    expect(summary.longVideoCount, 1);
    expect(
      summary.months
          .map((entry) => '${entry.month.year}-${entry.month.month}')
          .toList(),
      <String>['2026-5', '2024-5'],
    );
    expect(summary.months.map((entry) => entry.count).toList(), <int>[3, 1]);
    expect(
      summary.folders
          .map((entry) => '${entry.album.name}:${entry.count}')
          .toList(),
      <String>['Camera:2', 'OnThisDay:1', 'Screenshots:1'],
    );

    controller.setTask(OrganizeTask.screenshots);
    expect(identical(controller.taskPickerSummary, summary), isTrue);

    await controller.favoriteCurrent();
    final refreshed = controller.taskPickerSummary;
    expect(identical(refreshed, summary), isFalse);
    expect(refreshed.unsortedCount, 3);
    expect(refreshed.screenshotCount, 0);
    expect(refreshed.recentCount, 2);
  });

  test('importing, renaming and removing a gallery album', () async {
    final gallery = FakeGalleryService(
      assets: <GalleryAsset>[
        sampleAsset('t1', title: 'T1.jpg', relativePath: 'DCIM/Trips/'),
        sampleAsset(
          't2',
          title: 'T2.jpg',
          relativePath: 'DCIM/Trips/',
          createdAt: testNow.subtract(const Duration(hours: 20)),
        ),
        sampleAsset('c1', title: 'C1.jpg', relativePath: 'DCIM/Camera/'),
      ],
      albums: const <DeviceAlbum>[
        DeviceAlbum(
          id: 'b-triips',
          name: 'Trips',
          relativePath: 'DCIM/Trips/',
          count: 2,
        ),
      ],
    );
    final controller = await buildController(gallery: gallery);
    expect(controller.unsortedCount, 3);

    final album = controller.importDeviceAlbum(gallery.albums.first)!;
    expect(controller.unsortedCount, 1);
    expect(controller.assetsForAlbum(album.id), hasLength(2));

    final renamed = await controller.renameAlbum(
      album.id,
      'Holiday',
      renameInGallery: true,
    );
    expect(renamed, isTrue);
    expect(album.name, 'Holiday');
    expect(controller.albumById(album.id)!.name, 'Holiday');
    expect(gallery.moveCalls, hasLength(1));
    expect(gallery.moveCalls.single.targetPath, 'DCIM/Holiday/');
    expect(
      gallery.moveCalls.single.ids.toSet(),
      <String>{'t1', 't2'},
    );
    expect(controller.assetsForAlbum(album.id), hasLength(2));
    expect(controller.unsortedCount, 1);

    final removed = controller.removeAlbum(album.id);
    expect(removed, isTrue);
    expect(controller.albumById(album.id), isNull);
    expect(controller.unsortedCount, 3);
  });

  test('onboarding, favorites and album metadata survive a restart', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final store = await seededStore();
    final controller = await buildController(gallery: gallery, store: store);
    final album = controller.createAlbum(name: 'Trips', linkToGallery: true)!;

    await controller.moveCurrentToAlbum(album.id);
    await controller.trashCurrent();
    await controller.favoriteCurrent();
    expect(controller.pendingMoveCount, 1);
    expect(controller.pendingDeleteCount, 1);
    expect(controller.favoriteAssets.map((a) => a.id), contains('a4'));

    final restartedGallery = FakeGalleryService(assets: sampleLibrary());
    final restarted = await buildController(
      gallery: restartedGallery,
      store: store,
    );
    expect(restarted.onboardingDone, isTrue);
    expect(restarted.albums, hasLength(1));
    expect(restarted.albums.single.name, 'Trips');
    expect(restarted.pendingMoveCount, 1);
    expect(restarted.pendingDeleteCount, 1);
    expect(restarted.favoriteAssets.map((a) => a.id), contains('a4'));
    expect(idsOf(restarted.unsortedAssets), <String>['a5']);
    expect(restarted.assetById('a1'), isNotNull);
  });

  test('album membership is tracked without moving files for virtual albums',
      () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(
      name: 'Inbox Zero',
      linkToGallery: false,
    )!;
    expect(album.relativePath, isNull);
    await controller.moveCurrentToAlbum(album.id);
    final result = await controller.applyPendingChanges();
    expect(result.finished, isTrue);
    expect(result.moved, 1);
    expect(gallery.moveCalls, isEmpty);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a1']);
    expect(controller.unsortedCount, 3);
    expect(controller.assetById('a1')!.relativePath, 'DCIM/Camera/');
  });

  test('album membership cache follows moves and sort changes', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(
      name: 'Cached',
      linkToGallery: false,
    )!;

    await controller.moveCurrentToAlbum(album.id);
    await controller.moveCurrentToAlbum(album.id);
    expect(controller.assetsInAlbumCount(album.id), 2);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a1', 'a2']);
    expect(controller.albumCover(album)?.id, 'a1');

    await controller.setAlbumSort(album.id, AlbumSort.oldest);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a2', 'a1']);
    expect(controller.albumCover(album)?.id, 'a2');

    await controller.setAlbumSort(album.id, AlbumSort.newest);
    expect(idsOf(controller.assetsForAlbum(album.id)), <String>['a1', 'a2']);
    expect(controller.albumCover(album)?.id, 'a1');
  });

  test('local reset forgets SweepBox metadata only', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(name: 'Trips', linkToGallery: true);
    expect(album, isNotNull);
    await controller.moveCurrentToAlbum(album!.id);
    await controller.trashCurrent();
    expect(controller.pendingChangeCount, 2);

    await controller.resetLocalData();
    expect(controller.albums, isEmpty);
    expect(controller.pendingChangeCount, 0);
    expect(controller.canUndo, isFalse);
    expect(controller.unsortedCount, 4);
    expect(controller.assetCount, 5);
    expect(gallery.assets, isNotEmpty);
  });

  test('limited access can be expanded from the app', () async {
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      permission: MediaPermission.limited,
    );
    final controller = await buildController(gallery: gallery);
    expect(controller.limitedAccess, isTrue);
    expect(controller.assetCount, 5);

    gallery.permission = MediaPermission.authorized;
    gallery.onPresentLimited = () {
      gallery.assets.add(
        sampleAsset(
          'a6',
          title: 'IMG_0006.jpg',
          createdAt: testNow.subtract(const Duration(hours: 7)),
        ),
      );
    };
    await controller.manageLimitedAccess();
    expect(gallery.presentLimitedCount, 1);
    expect(controller.limitedAccess, isFalse);
    expect(controller.assetCount, 6);
    expect(controller.lastError, isNull);
  });

  test('a library load failure is surfaced and can be retried', () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    gallery.loadError = Exception('boom');
    final controller = await buildController(gallery: gallery);
    expect(controller.assetCount, 0);
    expect(controller.lastError, contains('boom'));

    gallery.loadError = null;
    await controller.refreshPermissionAndLibrary();
    expect(controller.lastError, isNull);
    expect(controller.assetCount, 5);
  });

  test('resuming after a permission change reloads the library', () async {
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      permission: MediaPermission.limited,
    );
    final controller = await buildController(gallery: gallery);
    expect(controller.limitedAccess, isTrue);
    final loadsBefore = gallery.loadCount;

    gallery.permission = MediaPermission.authorized;
    gallery.assets.add(
      sampleAsset(
        'a7',
        title: 'IMG_0007.jpg',
        createdAt: testNow.subtract(const Duration(hours: 8)),
      ),
    );
    await controller.handleAppResume();
    expect(controller.limitedAccess, isFalse);
    expect(gallery.loadCount, greaterThan(loadsBefore));
    expect(controller.assetCount, 6);
  });

  test('duplicate scan hashes images in batches and reuses its cache',
      () async {
    final thumbnail = _duplicateTestThumbnail();
    final gallery = FakeGalleryService(assets: sampleLibrary())
      ..thumbnails['a1'] = thumbnail
      ..thumbnails['a2'] = thumbnail
      ..thumbnails['a5'] = thumbnail;
    final controller = await buildController(gallery: gallery);

    controller.setTask(OrganizeTask.duplicates);
    await _waitForDuplicateScan(controller);
    expect(
      controller.queue.map((asset) => asset.id).toList(),
      <String>['a1', 'a2', 'a5'],
    );
    expect(gallery.thumbnailRequests.keys.toSet(), <String>{'a1', 'a2', 'a5'});
    expect(gallery.thumbnailRequests['a4'], isNull);

    // Leaving and re-entering the view must not rescan when nothing changed.
    controller.setTask(OrganizeTask.unsorted);
    controller.setTask(OrganizeTask.duplicates);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(_thumbnailRequestCount(gallery), 3);

    // A library refresh marks the view dirty, but existing hashes are reused.
    await controller.loadLibrary();
    controller.setTask(OrganizeTask.unsorted);
    controller.setTask(OrganizeTask.duplicates);
    await _waitForDuplicateScan(controller);
    expect(_thumbnailRequestCount(gallery), 3);
  });

  test('an empty duplicate result is not rescanned on every view entry',
      () async {
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);

    controller.setTask(OrganizeTask.duplicates);
    await _waitForDuplicateScan(controller);
    expect(controller.queue, isEmpty);
    expect(_thumbnailRequestCount(gallery), 3);

    controller.setTask(OrganizeTask.unsorted);
    controller.setTask(OrganizeTask.duplicates);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(_thumbnailRequestCount(gallery), 3);
  });
}

int _thumbnailRequestCount(FakeGalleryService gallery) {
  return gallery.thumbnailRequests.values
      .fold<int>(0, (sum, count) => sum + count);
}

Future<void> _waitForDuplicateScan(AppController controller) async {
  for (var i = 0; i < 1000; i++) {
    if (!controller.scanningDuplicates) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('duplicate scan did not finish');
}

Uint8List _duplicateTestThumbnail() {
  final image = img.Image(width: 32, height: 32);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      image.setPixelRgb(
        x,
        y,
        (x * 8) % 256,
        (y * 8) % 256,
        ((x + y) * 4) % 256,
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}
