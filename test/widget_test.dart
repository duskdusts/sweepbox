import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepbox/app.dart';
import 'package:sweepbox/models.dart';
import 'package:sweepbox/pages/organize/organize_photo_card.dart';
import 'package:sweepbox/services/gallery_service.dart';
import 'package:sweepbox/state/app_controller.dart';
import 'package:sweepbox/widgets/common.dart';

import 'support/fakes.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpApp(WidgetTester tester, AppController controller) async {
  await tester.pumpWidget(SweepBoxApp(controller: controller));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch walks through onboarding into the main shell',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      requestPermissionResult: MediaPermission.authorized,
    );
    final controller = await buildController(
      gallery: gallery,
      onboardingDone: false,
    );
    await _pumpApp(tester, controller);
    await tester.pump(const Duration(milliseconds: 60));

    expect(find.text('Welcome to SweepBox ✨'), findsOneWidget);
    expect(controller.onboardingDone, isFalse);

    await tester.tap(find.text('Learn how'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('Swipe up to Trash!'), findsOneWidget);

    await tester.tap(find.text('Got it!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('Tap Album to Sort!'), findsOneWidget);

    await tester.tap(find.text('Okay!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('Ready to Organize your Photos?'), findsOneWidget);

    await tester.tap(find.text('Allow Media Access'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('Organizer Reminders'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('You are ready!'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(controller.onboardingDone, isTrue);
    expect(
      find.byKey(const ValueKey<String>('nav_organize')),
      findsOneWidget,
    );
    expect(find.text('UNSORTED'), findsOneWidget);
  });

  testWidgets('sorting into an album shows pending changes and applies',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    final album = controller.createAlbum(name: 'Trips', linkToGallery: true)!;
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('UNSORTED'), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);
    expect(controller.queueLength, 4);

    await tester.tap(find.text('Trips'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller.pendingMoveCount, 1);
    expect(find.text('1 PENDING CHANGE'), findsOneWidget);
    expect(find.text('APPLY'), findsOneWidget);

    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();
    expect(find.text('Apply Changes?'), findsOneWidget);
    expect(find.text('Apply Changes (1)'), findsOneWidget);

    await tester.tap(find.text('Apply Changes (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Success!'), findsOneWidget);
    expect(controller.pendingChangeCount, 0);
    expect(controller.assetsForAlbum(album.id), hasLength(1));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Success!'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('swiping up moves the current photo to trash', (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(controller.pendingDeleteCount, 0);
    await tester.drag(
      find.byType(OrganizePhotoCard),
      const Offset(0, -240),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    expect(controller.pendingDeleteCount, 1);
    expect(find.text('1 PENDING CHANGE'), findsOneWidget);
    expect(find.text('Moved to Trash'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('photo viewer opens from the Photos tab and toggles favorite',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav_photos')));
    await tester.pumpAndSettle();
    expect(find.text('PHOTOS'), findsOneWidget);
    expect(find.byType(PhotoTile), findsWidgets);

    await tester.tap(find.byType(PhotoTile).first);
    await tester.pumpAndSettle();
    expect(find.text('1 / 5'), findsOneWidget);

    await tester.tap(find.text('Favorite'));
    await tester.pumpAndSettle();
    expect(controller.favoriteAssets.any((asset) => asset.id == 'a1'), isTrue);
    expect(find.text('Remove Favorite'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('More tab opens the premium page and a simulated subscription',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav_more')));
    await tester.pumpAndSettle();
    expect(find.text('SweepBox - Photo Manager'), findsOneWidget);
    expect(find.text('SweepBox Premium'), findsOneWidget);

    await tester.tap(find.text('SweepBox Premium'));
    await tester.pumpAndSettle();
    expect(find.text('Enjoy All Features'), findsOneWidget);
    expect(find.text('Try for Free'), findsOneWidget);

    await tester.tap(find.text('Try for Free'));
    await tester.pumpAndSettle();
    expect(find.text('Subscribe Successfully'), findsOneWidget);
    expect(controller.premium, isTrue);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a new album can be created from the Albums tab', (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav_albums')));
    await tester.pumpAndSettle();
    expect(find.text('ORGANIZED'), findsOneWidget);

    await tester.tap(find.byTooltip('Add Album'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create New Album').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Weekend');
    await tester.tap(find.text('CREATE'));
    await tester.pumpAndSettle();
    expect(controller.albums, hasLength(1));
    expect(controller.albums.single.name, 'Weekend');
    expect(find.text('Weekend'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('language preference switches the interface to Chinese',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await controller.setLanguagePreference('zh');
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('未分类'), findsOneWidget);
    expect(find.text('整理'), findsWidgets);
    expect(find.text('照片'), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('trash page permanently deletes a marked photo with confirmation',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(OrganizePhotoCard),
      const Offset(0, -240),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    expect(controller.pendingDeleteCount, 1);

    await tester.tap(find.byTooltip('Trash'));
    await tester.pumpAndSettle();
    expect(find.text('TRASH'), findsOneWidget);
    expect(find.text('delete photos to free up space'), findsOneWidget);
    expect(find.text('DELETE ALL PHOTOS'), findsOneWidget);

    await tester.tap(find.text('DELETE ALL PHOTOS'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this photo permanently?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('1 photo deleted!'), findsOneWidget);
    expect(controller.pendingDeleteCount, 0);
    expect(controller.assetCount, 4);
    expect(gallery.deleteCalls, hasLength(1));

    await tester.tap(find.text('Dismiss').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('an unorganized album opens its folder in the swipe organizer',
      (tester) async {
    _usePhoneViewport(tester);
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
          id: 'b-trips',
          name: 'Trips',
          relativePath: 'DCIM/Trips/',
          count: 2,
        ),
      ],
    );
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav_albums')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UNORGANIZED'));
    await tester.pumpAndSettle();
    expect(find.text('Trips'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('device_album_DCIM/Trips/')),
    );
    await tester.pumpAndSettle();
    expect(controller.currentTask, OrganizeTask.folder);
    expect(controller.taskFolderPath, 'DCIM/Trips/');
    expect(controller.currentAsset?.id, 't1');
    expect(find.text('Trips'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('t1')), findsOneWidget);
  });

  testWidgets('an existing gallery album can be imported and opened',
      (tester) async {
    _usePhoneViewport(tester);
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
          id: 'b-trips',
          name: 'Trips',
          relativePath: 'DCIM/Trips/',
          count: 2,
        ),
      ],
    );
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('nav_albums')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UNORGANIZED'));
    await tester.pumpAndSettle();
    expect(find.text('Trips'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('import_device_album_b-trips')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Import Existing Album...'), findsOneWidget);
    await tester.tap(find.text('IMPORT').last);
    await tester.pumpAndSettle();
    expect(controller.albums, hasLength(1));
    expect(controller.albums.single.name, 'Trips');
    expect(controller.unsortedCount, 1);

    await tester.tap(find.text('ORGANIZED'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('2 photos'), findsWidgets);
    expect(find.byType(PhotoTile), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('limited photo access shows a banner and can be expanded',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      permission: MediaPermission.limited,
    );
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(
      find.text('You have allowed access to selected photos only.'),
      findsOneWidget,
    );
    expect(controller.limitedAccess, isTrue);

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
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(gallery.presentLimitedCount, 1);
    expect(controller.limitedAccess, isFalse);
    expect(controller.assetCount, 6);
    expect(
      find.text('You have allowed access to selected photos only.'),
      findsNothing,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a media library error can be retried from the organize page',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    gallery.loadError = Exception('boom');
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('Could not load your library'), findsOneWidget);
    expect(find.textContaining('boom'), findsOneWidget);
    expect(controller.assetCount, 0);

    gallery.loadError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(controller.lastError, isNull);
    expect(controller.assetCount, 5);
    expect(find.text('UNSORTED'), findsOneWidget);
  });

  testWidgets('limited permission keeps onboarding on the permission page',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(
      assets: sampleLibrary(),
      permission: MediaPermission.notDetermined,
      requestPermissionResult: MediaPermission.limited,
    );
    final controller = await buildController(
      gallery: gallery,
      onboardingDone: false,
    );
    await _pumpApp(tester, controller);
    await tester.pump(const Duration(milliseconds: 60));

    await tester.tap(find.text('Learn how'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await tester.tap(find.text('Got it!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await tester.tap(find.text('Okay!'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));

    await tester.tap(find.text('Allow Media Access'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Continue with selected photos'), findsOneWidget);
    expect(
      find.text('You have allowed access to selected photos only.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Continue with selected photos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('Organizer Reminders'), findsOneWidget);
  });

  testWidgets('the top title switches smart views through the task picker',
      (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(find.text('UNSORTED'), findsOneWidget);
    expect(controller.currentAsset?.id, 'a1');

    await tester.tap(find.text('UNSORTED'));
    await tester.pumpAndSettle();
    expect(find.text('Screenshots'), findsOneWidget);
    await tester.tap(find.text('Screenshots'));
    await tester.pumpAndSettle();

    expect(controller.currentTask, OrganizeTask.screenshots);
    expect(controller.currentAsset?.id, 'a2');
    expect(find.text('SCREENSHOTS'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('a2')), findsOneWidget);
  });

  testWidgets('swiping left moves to the next card', (tester) async {
    _usePhoneViewport(tester);
    final gallery = FakeGalleryService(assets: sampleLibrary());
    final controller = await buildController(gallery: gallery);
    await _pumpApp(tester, controller);
    await tester.pumpAndSettle();

    expect(controller.currentAsset?.id, 'a1');
    await tester.drag(
      find.byType(OrganizePhotoCard),
      const Offset(-240, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    expect(controller.currentAsset?.id, 'a2');
    expect(find.byKey(const ValueKey<String>('a2')), findsOneWidget);
  });
}
