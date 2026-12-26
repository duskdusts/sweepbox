import 'package:flutter_test/flutter_test.dart';
import 'package:sweepbox/services/native_media_bridge.dart';
import 'package:sweepbox/services/photo_manager_gallery_service.dart';

class _FakeNativeBridge extends NativeMediaBridge {
  _FakeNativeBridge(this.result);

  final NativeMediaQueryResult result;

  @override
  Future<NativeMediaQueryResult> queryAll() async => result;
}

void main() {
  test('native MediaStore records become gallery assets and albums', () async {
    final service = PhotoManagerGalleryService(
      nativeBridge: _FakeNativeBridge(
        const NativeMediaQueryResult.success(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': '10',
            'type': 1,
            'title': 'A.jpg',
            'width': 4032,
            'height': 3024,
            'duration': 0,
            'created': 1766700000,
            'modified': 1766700100,
            'relativePath': 'DCIM/Camera/',
            'mimeType': 'image/jpeg',
            'favorite': false,
          },
          <String, dynamic>{
            'id': '20',
            'type': 2,
            'title': 'B.mp4',
            'width': 1920,
            'height': 1080,
            'duration': 12,
            'created': 1766800000,
            'modified': 1766800100,
            'relativePath': 'Movies/Trips/',
            'mimeType': 'video/mp4',
            'favorite': true,
          },
          <String, dynamic>{
            'id': '30',
            'type': 4,
            'title': 'ignored.bin',
          },
        ]),
      ),
    );

    final snapshot = await service.loadLibrary();

    expect(snapshot.assets, hasLength(2));
    expect(
      snapshot.assets.map((asset) => asset.id).toList(),
      <String>['20', '10'],
    );
    expect(snapshot.assets.first.isVideo, isTrue);
    expect(snapshot.assets.first.duration, const Duration(seconds: 12));
    expect(snapshot.assets.first.systemFavorite, isTrue);
    expect(snapshot.assets.first.albumPath, 'Movies/Trips/');
    expect(snapshot.assets.first.displayTitle, 'B.mp4');
    expect(snapshot.assets.last.isImage, isTrue);
    expect(snapshot.assets.last.width, 4032);
    expect(snapshot.albums, hasLength(2));
    expect(
      snapshot.albums.map((album) => album.name).toSet(),
      <String>{'Camera', 'Trips'},
    );
    expect(
      snapshot.albums.firstWhere((album) => album.name == 'Trips').count,
      1,
    );
  });
}
