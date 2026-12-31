import 'dart:math' as math;

enum MediaType { image, video, other }

/// Normalizes an Android MediaStore relative path so it can be compared safely.
///
/// [relativePath] values such as `Pictures/Trips/` and `Pictures/Trips` should
/// describe the same folder.  The empty value represents the library root.
String normalizeRelativePath(String? path) {
  if (path == null) return '';
  var value = path.replaceAll('\\', '/').trim();
  while (value.startsWith('/')) {
    value = value.substring(1);
  }
  if (value.isEmpty) return '';
  if (!value.endsWith('/')) value = '$value/';
  return value;
}

extension MediaTypeX on MediaType {
  bool get isVideo => this == MediaType.video;
  bool get isImage => this == MediaType.image;
}

/// Immutable view of a photo or video from the device library.
///
/// [native] is intentionally opaque: the UI talks to [GalleryService] for
/// thumbnails and mutations, while the production service stores a
/// photo_manager `AssetEntity` there.
class GalleryAsset {
  const GalleryAsset({
    required this.id,
    this.title,
    required this.type,
    required this.width,
    required this.height,
    required this.duration,
    required this.createdAt,
    this.modifiedAt,
    this.relativePath,
    this.mimeType,
    this.systemFavorite = false,
    this.systemTrashed = false,
    this.native,
  });

  final String id;
  final String? title;
  final MediaType type;
  final int width;
  final int height;
  final Duration duration;
  final DateTime createdAt;
  final DateTime? modifiedAt;
  final String? relativePath;
  final String? mimeType;
  final bool systemFavorite;
  final bool systemTrashed;
  final Object? native;

  bool get isVideo => type == MediaType.video;
  bool get isImage => type == MediaType.image;
  String get albumPath => normalizeRelativePath(relativePath);

  String get displayTitle {
    final value = title?.trim();
    if (value != null && value.isNotEmpty) return value;
    final time = createdAt;
    return 'IMG_${time.year}${_two(time.month)}${_two(time.day)}_${_two(time.hour)}${_two(time.minute)}${_two(time.second)}';
  }

  String get extension {
    final name = title ?? '';
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  bool get isScreenshot {
    final path = albumPath.toLowerCase();
    final name = (title ?? '').toLowerCase();
    return path.contains('screenshot') ||
        path.contains('screen_shot') ||
        path.contains('screen shot') ||
        path.contains('截屏') ||
        path.contains('截图') ||
        name.contains('screenshot') ||
        name.contains('screen_shot') ||
        name.contains('screen shot') ||
        name.contains('截屏') ||
        name.contains('截图');
  }

  GalleryAsset copyWith({
    String? title,
    MediaType? type,
    int? width,
    int? height,
    Duration? duration,
    DateTime? createdAt,
    DateTime? modifiedAt,
    String? relativePath,
    String? mimeType,
    bool? systemFavorite,
    bool? systemTrashed,
    Object? native,
  }) {
    return GalleryAsset(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      width: width ?? this.width,
      height: height ?? this.height,
      duration: duration ?? this.duration,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      relativePath: relativePath ?? this.relativePath,
      mimeType: mimeType ?? this.mimeType,
      systemFavorite: systemFavorite ?? this.systemFavorite,
      systemTrashed: systemTrashed ?? this.systemTrashed,
      native: native ?? this.native,
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// A gallery folder reported by the operating system.
class DeviceAlbum {
  const DeviceAlbum({
    required this.id,
    required this.name,
    required this.relativePath,
    required this.count,
    this.cover,
  });

  final String id;
  final String name;
  final String relativePath;
  final int count;
  final GalleryAsset? cover;
}

/// One month row in the Organize smart-view picker.
class TaskPickerMonth {
  const TaskPickerMonth({required this.month, required this.count});

  final DateTime month;
  final int count;
}

/// One folder row in the Organize smart-view picker.
class TaskPickerFolder {
  const TaskPickerFolder({required this.album, required this.count});

  final DeviceAlbum album;
  final int count;
}

/// Cached counts shown when the Organize title sheet is opened.
class TaskPickerSummary {
  const TaskPickerSummary({
    required this.unsortedCount,
    required this.recentCount,
    required this.onThisDayCount,
    required this.screenshotCount,
    required this.videoCount,
    required this.longVideoCount,
    required this.months,
    required this.folders,
  });

  final int unsortedCount;
  final int recentCount;
  final int onThisDayCount;
  final int screenshotCount;
  final int videoCount;
  final int longVideoCount;
  final List<TaskPickerMonth> months;
  final List<TaskPickerFolder> folders;
}

enum AlbumSort { newest, oldest, name }

extension AlbumSortX on AlbumSort {
  String get storageName => name;
}

/// An album that SweepBox manages.
///
/// Linked albums own a real folder in the device gallery.  Unlinked albums are
/// virtual SweepBox albums: their photos stay where they are and membership is
/// tracked locally.
class ManagedAlbum {
  ManagedAlbum({
    required this.id,
    required this.name,
    required this.relativePath,
    required this.linkedToGallery,
    required this.createdAt,
    this.pinned = false,
    this.sort = AlbumSort.newest,
    this.coverAssetId,
    this.fromGallery = false,
  });

  final String id;
  String name;
  String? relativePath;
  bool linkedToGallery;
  final DateTime createdAt;
  bool pinned;
  AlbumSort sort;
  String? coverAssetId;
  final bool fromGallery;

  String? get normalizedPath {
    if (relativePath == null || relativePath!.trim().isEmpty) return null;
    return normalizeRelativePath(relativePath);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'relativePath': relativePath,
        'linkedToGallery': linkedToGallery,
        'createdAt': createdAt.toIso8601String(),
        'pinned': pinned,
        'sort': sort.name,
        'coverAssetId': coverAssetId,
        'fromGallery': fromGallery,
      };

  factory ManagedAlbum.fromJson(Map<String, Object?> json) {
    final sortName = json['sort'] as String?;
    final sort = AlbumSort.values.firstWhere(
      (value) => value.name == sortName,
      orElse: () => AlbumSort.newest,
    );
    return ManagedAlbum(
      id: json['id'] as String? ?? _fallbackId(),
      name: (json['name'] as String? ?? 'Album').trim(),
      relativePath: json['relativePath'] as String?,
      linkedToGallery: json['linkedToGallery'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pinned: json['pinned'] as bool? ?? false,
      sort: sort,
      coverAssetId: json['coverAssetId'] as String?,
      fromGallery: json['fromGallery'] as bool? ?? false,
    );
  }

  static String _fallbackId() =>
      'album_${DateTime.now().microsecondsSinceEpoch}_${math.Random().nextInt(1 << 20)}';
}

class LibrarySnapshot {
  const LibrarySnapshot({required this.assets, required this.albums});

  final List<GalleryAsset> assets;

  /// All real folders reported by the gallery.
  final List<DeviceAlbum> albums;
}

enum UndoType { trash, favorite, move }

class UndoEntry {
  const UndoEntry({required this.type, required this.assetId, this.albumId});

  final UndoType type;
  final String assetId;
  final String? albumId;
}

enum OrganizeTask {
  unsorted,
  recent,
  screenshots,
  duplicates,
  videos,
  longVideos,
  onThisDay,
  month,
  folder,
}

class ApplyResult {
  const ApplyResult({
    required this.moved,
    required this.deleted,
    required this.remainingMoves,
    required this.remainingDeletes,
    required this.hadError,
  });

  final int moved;
  final int deleted;
  final int remainingMoves;
  final int remainingDeletes;
  final bool hadError;

  int get totalApplied => moved + deleted;
  bool get nothingApplied => totalApplied == 0;
  bool get finished =>
      remainingMoves == 0 && remainingDeletes == 0 && !hadError;
  bool get partial =>
      !nothingApplied && (remainingMoves > 0 || remainingDeletes > 0);
}
