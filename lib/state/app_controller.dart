import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show ImageProvider;

import '../models.dart';
import '../services/duplicate_detector.dart';
import '../services/gallery_service.dart';
import '../services/key_value_store.dart';

/// The complete application state and all media-library mutations.
///
/// State that must survive an app restart (managed albums, local favorites,
/// pending changes and preferences) is serialized as one JSON document.  Undo
/// history is intentionally session-only, matching the original app's
/// "undo last actions while organizing" behaviour.
class AppController extends ChangeNotifier {
  AppController({
    required this.gallery,
    required this.store,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final GalleryService gallery;
  final KeyValueStore store;
  final DateTime Function() _now;

  static const int _maxUndo = 50;
  static const Duration _recentWindow = Duration(days: 30);
  static const int _longVideoSeconds = 60;
  static const int _duplicateHashBatchSize = 256;
  static const int _duplicateThumbnailConcurrency = 8;

  bool _initialized = false;
  bool _loadingLibrary = false;
  bool _applying = false;
  MediaPermission _permission = MediaPermission.notDetermined;
  String? _lastError;

  bool _onboardingDone = false;
  bool _premium = false;
  bool _remindersEnabled = true;
  String _languagePreference = 'system';
  final ValueNotifier<String> languagePreferenceNotifier =
      ValueNotifier<String>('system');
  final ValueNotifier<double> duplicateProgressNotifier =
      ValueNotifier<double>(0);
  final ValueNotifier<int> _organizeRevisionNotifier = ValueNotifier<int>(0);

  List<GalleryAsset> _assets = <GalleryAsset>[];
  Map<String, GalleryAsset> _assetById = <String, GalleryAsset>{};
  List<DeviceAlbum> _deviceAlbums = <DeviceAlbum>[];
  List<ManagedAlbum> _albums = <ManagedAlbum>[];
  final Set<String> _localFavoriteIds = <String>{};
  final Map<String, String> _localMembership = <String, String>{};
  final Map<String, String> _pendingMoves = <String, String>{};
  final List<String> _pendingDeleteIds = <String>[];
  final Set<String> _pendingDeleteSet = <String>{};
  final List<UndoEntry> _undoStack = <UndoEntry>[];
  final Map<String, Future<int?>> _sizeFutures = <String, Future<int?>>{};
  final Map<String, int> _duplicateHashCache = <String, int>{};
  TaskPickerSummary? _taskPickerSummary;
  Set<String>? _albumIdsCache;
  Map<String, String>? _linkedAlbumPathCache;
  Map<String, List<GalleryAsset>>? _albumMembersCache;

  OrganizeTask _task = OrganizeTask.unsorted;
  DateTime? _taskMonth;
  String? _taskFolderPath;
  int _index = 0;
  List<GalleryAsset>? _cachedQueue;
  List<GalleryAsset>? _cachedUnsorted;
  bool _queueDirty = true;
  int _albumSequence = 0;

  bool _scanningDuplicates = false;
  double _duplicateProgress = 0;
  bool _duplicatesDirty = true;
  bool _duplicatesScanned = false;
  List<List<String>> _duplicateGroups = <List<String>>[];
  int _duplicateGeneration = 0;

  Future<void>? _initialization;

  // ---------------------------------------------------------------------------
  // Simple getters
  // ---------------------------------------------------------------------------

  bool get initialized => _initialized;
  bool get loadingLibrary => _loadingLibrary;
  bool get applying => _applying;
  MediaPermission get permission => _permission;
  bool get hasMediaAccess => _permission.isGranted;
  bool get limitedAccess => _permission.isLimited;
  String? get lastError => _lastError;

  bool get onboardingDone => _onboardingDone;
  bool get premium => _premium;
  bool get remindersEnabled => _remindersEnabled;
  String get languagePreference => _languagePreference;
  ValueListenable<String> get languageListenable => languagePreferenceNotifier;

  List<GalleryAsset> get assets => _assets;
  List<DeviceAlbum> get deviceAlbums => _deviceAlbums;
  int get assetCount => _assets.length;

  List<ManagedAlbum> get albums {
    final sorted = List<ManagedAlbum>.from(_albums);
    sorted.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return a.createdAt.compareTo(b.createdAt);
    });
    return sorted;
  }

  List<GalleryAsset> get visibleAssets {
    return _assets
        .where((asset) => !_pendingDeleteSet.contains(asset.id))
        .toList(growable: false);
  }

  List<GalleryAsset> get favoriteAssets {
    return _assets
        .where(
          (asset) => isFavorite(asset) && !_pendingDeleteSet.contains(asset.id),
        )
        .toList(growable: false);
  }

  List<GalleryAsset> get pendingDeleteAssets {
    final result = <GalleryAsset>[];
    for (final id in _pendingDeleteIds.reversed) {
      final asset = _assetById[id];
      if (asset != null) result.add(asset);
    }
    return result;
  }

  int get pendingDeleteCount => _pendingDeleteIds.length;
  int get pendingMoveCount => _pendingMoves.length;
  int get pendingChangeCount => _pendingDeleteIds.length + _pendingMoves.length;
  bool get hasPendingChanges => pendingChangeCount > 0;
  bool get canUndo => _undoStack.isNotEmpty;
  int get undoDepth => _undoStack.length;

  OrganizeTask get currentTask => _task;
  DateTime? get taskMonth => _taskMonth;
  String? get taskFolderPath => _taskFolderPath;
  bool get scanningDuplicates => _scanningDuplicates;
  double get duplicateProgress => _duplicateProgress;
  ValueListenable<double> get duplicateProgressListenable =>
      duplicateProgressNotifier;

  /// Lightweight notifier for state rendered only by the Organize tab
  /// (selected task, queue index, duplicate-scan UI).
  ///
  /// Keeping these changes off [ChangeNotifier] avoids rebuilding the
  /// Photos/Albums/More tabs on every swipe or smart-view switch.
  ValueListenable<int> get organizeRevisionListenable =>
      _organizeRevisionNotifier;

  /// Cached smart-view counts for the Organize title sheet.
  TaskPickerSummary get taskPickerSummary =>
      _taskPickerSummary ??= _buildTaskPickerSummary();

  TaskPickerSummary _buildTaskPickerSummary() {
    final base = unsortedAssets;
    final now = _now();
    final recentCutoff = now.subtract(_recentWindow);
    var recentCount = 0;
    var onThisDayCount = 0;
    var screenshotCount = 0;
    var videoCount = 0;
    var longVideoCount = 0;
    final monthCounts = <DateTime, int>{};
    final pathCounts = <String, int>{};
    for (final asset in base) {
      if (!asset.createdAt.isBefore(recentCutoff)) recentCount++;
      if (asset.createdAt.month == now.month &&
          asset.createdAt.day == now.day) {
        onThisDayCount++;
      }
      if (asset.isScreenshot) screenshotCount++;
      if (asset.isVideo) {
        videoCount++;
        if (asset.duration.inSeconds >= _longVideoSeconds) longVideoCount++;
      }
      final month = DateTime(asset.createdAt.year, asset.createdAt.month);
      monthCounts[month] = (monthCounts[month] ?? 0) + 1;
      final path = asset.albumPath;
      if (path.isNotEmpty) {
        pathCounts[path] = (pathCounts[path] ?? 0) + 1;
      }
    }

    final months = monthCounts.entries
        .map(
          (entry) => TaskPickerMonth(
            month: entry.key,
            count: entry.value,
          ),
        )
        .toList(growable: false)
      ..sort((a, b) => b.month.compareTo(a.month));

    final managedPaths = _linkedPaths();
    final seenPaths = <String>{};
    final folders = <TaskPickerFolder>[];
    for (final album in _deviceAlbums) {
      final path = album.relativePath;
      if (managedPaths.contains(path) || !seenPaths.add(path)) continue;
      final count = pathCounts[path] ?? 0;
      if (count == 0) continue;
      folders.add(TaskPickerFolder(album: album, count: count));
    }
    folders.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) return byCount;
      return a.album.name.toLowerCase().compareTo(b.album.name.toLowerCase());
    });

    return TaskPickerSummary(
      unsortedCount: base.length,
      recentCount: recentCount,
      onThisDayCount: onThisDayCount,
      screenshotCount: screenshotCount,
      videoCount: videoCount,
      longVideoCount: longVideoCount,
      months: months,
      folders: folders,
    );
  }

  int get currentIndex {
    final length = queue.length;
    if (length == 0) return 0;
    return _index.clamp(0, length - 1);
  }

  GalleryAsset? get currentAsset {
    final items = queue;
    if (items.isEmpty) return null;
    final clamped = _index.clamp(0, items.length - 1);
    _index = clamped;
    return items[clamped];
  }

  int get queueLength => queue.length;

  List<GalleryAsset> get queue {
    if (!_queueDirty && _cachedQueue != null) return _cachedQueue!;
    _cachedQueue = _buildQueue();
    _queueDirty = false;
    return _cachedQueue!;
  }

  List<GalleryAsset> get unsortedAssets {
    _ensureQueueBuilt();
    return _cachedUnsorted ?? const <GalleryAsset>[];
  }

  int get unsortedCount => unsortedAssets.length;

  int get organizedCount => _assets.length - unsortedCount;

  double get organizeProgress {
    if (_assets.isEmpty) return 0;
    return ((_assets.length - unsortedCount) / _assets.length).clamp(0, 1);
  }

  bool isFavorite(GalleryAsset asset) =>
      asset.systemFavorite || _localFavoriteIds.contains(asset.id);

  List<DeviceAlbum> get unmanagedDeviceAlbums {
    final managed = _linkedPaths();
    return _deviceAlbums
        .where((album) => !managed.contains(album.relativePath))
        .toList(growable: false);
  }

  GalleryAsset? assetById(String id) => _assetById[id];

  ManagedAlbum? albumById(String id) {
    for (final album in _albums) {
      if (album.id == id) return album;
    }
    return null;
  }

  void _ensureAlbumCaches() {
    if (_albumIdsCache != null && _linkedAlbumPathCache != null) return;
    final ids = <String>{};
    final linkedPaths = <String, String>{};
    for (final album in _albums) {
      ids.add(album.id);
      if (!album.linkedToGallery) continue;
      final path = album.normalizedPath;
      if (path == null || path.isEmpty) continue;
      linkedPaths.putIfAbsent(path, () => album.id);
    }
    _albumIdsCache = ids;
    _linkedAlbumPathCache = linkedPaths;
  }

  void _ensureAlbumMembersCache() {
    _ensureAlbumCaches();
    if (_albumMembersCache != null) return;
    final grouped = <String, List<GalleryAsset>>{};
    for (final asset in _assets) {
      final albumId = albumIdOfAsset(asset);
      if (albumId == null) continue;
      grouped.putIfAbsent(albumId, () => <GalleryAsset>[]).add(asset);
    }
    final result = <String, List<GalleryAsset>>{};
    for (final album in _albums) {
      final members = grouped[album.id];
      if (members == null || members.isEmpty) {
        result[album.id] = const <GalleryAsset>[];
        continue;
      }
      final sorted = List<GalleryAsset>.from(members);
      switch (album.sort) {
        case AlbumSort.newest:
          sorted.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        case AlbumSort.oldest:
          sorted.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        case AlbumSort.name:
          sorted.sort((a, b) {
            final byName = a.displayTitle
                .toLowerCase()
                .compareTo(b.displayTitle.toLowerCase());
            if (byName != 0) return byName;
            return b.createdAt.compareTo(a.createdAt);
          });
      }
      result[album.id] = sorted;
    }
    _albumMembersCache = result;
  }

  void _invalidateAlbumCaches() {
    _albumIdsCache = null;
    _linkedAlbumPathCache = null;
    _albumMembersCache = null;
  }

  int assetsInAlbumCount(String albumId) {
    final album = albumById(albumId);
    if (album == null) return 0;
    _ensureAlbumMembersCache();
    return _albumMembersCache![albumId]?.length ?? 0;
  }

  List<GalleryAsset> assetsForAlbum(String albumId) {
    final album = albumById(albumId);
    if (album == null) return const <GalleryAsset>[];
    _ensureAlbumMembersCache();
    final members = _albumMembersCache![albumId];
    if (members == null || members.isEmpty) return const <GalleryAsset>[];
    return List<GalleryAsset>.from(members);
  }

  GalleryAsset? albumCover(ManagedAlbum album) {
    final explicit = album.coverAssetId;
    if (explicit != null) {
      final asset = _assetById[explicit];
      if (asset != null && albumIdOfAsset(asset) == album.id) return asset;
    }
    _ensureAlbumMembersCache();
    final members = _albumMembersCache![album.id];
    return members == null || members.isEmpty ? null : members.first;
  }

  int assetsInPathCount(String relativePath) {
    final path = normalizeRelativePath(relativePath);
    var count = 0;
    for (final asset in _assets) {
      if (asset.albumPath == path) count++;
    }
    return count;
  }

  List<GalleryAsset> assetsInPath(String relativePath) {
    final path = normalizeRelativePath(relativePath);
    return _assets
        .where((asset) => asset.albumPath == path)
        .toList(growable: false);
  }

  /// The managed album that currently owns [asset].
  ///
  /// Pending moves win over committed state so the UI updates immediately
  /// while the real gallery move waits for "Apply Changes".
  String? albumIdOfAsset(GalleryAsset asset) {
    _ensureAlbumCaches();
    final pending = _pendingMoves[asset.id];
    if (pending != null && (_albumIdsCache?.contains(pending) ?? false)) {
      return pending;
    }
    final local = _localMembership[asset.id];
    if (local != null && (_albumIdsCache?.contains(local) ?? false)) {
      return local;
    }
    final path = asset.albumPath;
    if (path.isEmpty) return null;
    return _linkedAlbumPathCache?[path];
  }

  List<GalleryAsset> timelineAssets() {
    final result = visibleAssets.toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<int?> fileSizeFor(GalleryAsset asset) {
    return _sizeFutures.putIfAbsent(asset.id, () async {
      try {
        return await gallery.fileSize(asset);
      } catch (_) {
        return null;
      }
    });
  }

  ImageProvider imageProvider(
    GalleryAsset asset, {
    int? thumbnailSize,
    bool original = false,
  }) {
    return gallery.imageProvider(
      asset,
      original: original,
      thumbnailSize: thumbnailSize ?? 320,
    );
  }

  Future<String?> filePathForShare(GalleryAsset asset) =>
      gallery.filePath(asset);

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  Future<void> initialize() {
    return _initialization ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    await _loadState();
    if (_onboardingDone) {
      _permission = await gallery.currentPermission();
    }
    _initialized = true;
    notifyListeners();
    if (_onboardingDone && _permission.isGranted) await loadLibrary();
  }

  Future<void> refreshPermissionAndLibrary() async {
    final current = await gallery.currentPermission();
    _permission = current;
    notifyListeners();
    if (current.isGranted) await loadLibrary();
  }

  Future<MediaPermission> requestMediaPermission() async {
    final result = await gallery.requestPermission();
    _permission = result;
    notifyListeners();
    if (result.isGranted) await loadLibrary();
    return result;
  }

  /// Re-checks permission on resume.
  ///
  /// This matters on Android 14+, where a user may switch from "selected
  /// photos" to "allow all" in system settings, or grant access while the app
  /// was in the background.  If the grant changed or the library is still
  /// empty, reload everything.
  Future<void> handleAppResume() async {
    if (!_initialized || !_onboardingDone) return;
    final current = await gallery.currentPermission();
    final changed = current != _permission;
    _permission = current;
    if (changed) notifyListeners();
    if (current.isGranted && (changed || _assets.isEmpty)) {
      await loadLibrary();
    }
  }

  /// Lets an Android 14+ user add more photos to a limited selection (or
  /// falls back to the system settings screen on older implementations).
  Future<void> manageLimitedAccess() async {
    await gallery.presentLimited();
    final current = await gallery.currentPermission();
    _permission = current;
    notifyListeners();
    if (current.isGranted) await loadLibrary();
  }

  Future<void> openSystemSettings() => gallery.openSettings();

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    await _persist();
    notifyListeners();
  }

  Future<void> replayOnboarding() async {
    _onboardingDone = false;
    await _persist();
    notifyListeners();
  }

  Future<void> setLanguagePreference(String value) async {
    _languagePreference = switch (value) {
      'zh' || 'en' => value,
      _ => 'system',
    };
    languagePreferenceNotifier.value = _languagePreference;
    await _persist();
    notifyListeners();
  }

  Future<void> setPremium(bool value) async {
    _premium = value;
    await _persist();
    notifyListeners();
  }

  Future<void> setRemindersEnabled(bool value) async {
    _remindersEnabled = value;
    await _persist();
    notifyListeners();
  }

  /// Clears SweepBox's own metadata.  Photos and real gallery folders are left
  /// untouched; every managed album is forgotten instead of deleted.
  Future<void> resetLocalData() async {
    _albums.clear();
    _localMembership.clear();
    _localFavoriteIds.clear();
    _pendingMoves.clear();
    _pendingDeleteIds.clear();
    _pendingDeleteSet.clear();
    _undoStack.clear();
    _sizeFutures.clear();
    _duplicateGroups = <List<String>>[];
    _duplicatesDirty = true;
    _duplicatesScanned = false;
    _setDuplicateProgress(0);
    _task = OrganizeTask.unsorted;
    _taskMonth = null;
    _taskFolderPath = null;
    _index = 0;
    _markQueueDirty();
    notifyListeners();
    await _persist();
  }

  Future<void> loadLibrary() async {
    if (_loadingLibrary) return;
    _loadingLibrary = true;
    _lastError = null;
    notifyListeners();
    try {
      final snapshot = await gallery.loadLibrary();
      final sortedAssets = List<GalleryAsset>.from(snapshot.assets)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _assets = sortedAssets;
      _deviceAlbums = List<DeviceAlbum>.from(snapshot.albums);
      _assetById = <String, GalleryAsset>{
        for (final asset in _assets) asset.id: asset,
      };
      _reconcileAfterLoad();
      _duplicatesDirty = true;
      _duplicatesScanned = false;
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _loadingLibrary = false;
      _markQueueDirty();
      notifyListeners();
      await _persist();
    }
  }

  void _reconcileAfterLoad() {
    final assetIds = _assetById.keys.toSet();
    final albumIds = _albums.map((album) => album.id).toSet();

    _pendingMoves.removeWhere(
      (assetId, albumId) =>
          !assetIds.contains(assetId) || !albumIds.contains(albumId),
    );
    final seenDeletes = <String>{};
    _pendingDeleteIds.removeWhere(
      (id) => !assetIds.contains(id) || !seenDeletes.add(id),
    );
    _pendingDeleteSet
      ..clear()
      ..addAll(_pendingDeleteIds);
    _localFavoriteIds.removeWhere((id) => !assetIds.contains(id));
    _localMembership.removeWhere(
      (assetId, albumId) =>
          !assetIds.contains(assetId) || !albumIds.contains(albumId),
    );
    _undoStack.removeWhere((entry) => !assetIds.contains(entry.assetId));
    for (final album in _albums) {
      if (album.coverAssetId != null &&
          !assetIds.contains(album.coverAssetId)) {
        album.coverAssetId = null;
      }
    }
    _sizeFutures.removeWhere((id, _) => !assetIds.contains(id));
    _duplicateHashCache.removeWhere((id, _) => !assetIds.contains(id));
    _markQueueDirty();
  }

  // ---------------------------------------------------------------------------
  // Task / queue navigation
  // ---------------------------------------------------------------------------

  void setTask(OrganizeTask task, {DateTime? month, String? folderPath}) {
    _task = task;
    _taskMonth = task == OrganizeTask.month ? month : null;
    _taskFolderPath =
        task == OrganizeTask.folder ? normalizeRelativePath(folderPath) : null;
    _index = 0;
    _markQueueDirty(
      invalidateTaskSummary: false,
      invalidateAlbumCaches: false,
    );
    _organizeRevisionNotifier.value++;
    if (task == OrganizeTask.duplicates &&
        (_duplicatesDirty || !_duplicatesScanned)) {
      unawaited(_scanDuplicates());
    }
  }

  void nextPhoto() {
    final items = queue;
    if (items.length <= 1) return;
    _index = (_index + 1) % items.length;
    _organizeRevisionNotifier.value++;
  }

  void previousPhoto() {
    final items = queue;
    if (items.length <= 1) return;
    _index = (_index - 1 + items.length) % items.length;
    _organizeRevisionNotifier.value++;
  }

  /// Jump to a known asset, for example when restoring it with Undo.
  void focusAsset(String assetId) {
    final items = queue;
    final index = items.indexWhere((asset) => asset.id == assetId);
    if (index >= 0) {
      _index = index;
      _organizeRevisionNotifier.value++;
    }
  }

  void _setDuplicateProgress(double value) {
    _duplicateProgress = value.clamp(0.0, 1.0).toDouble();
    duplicateProgressNotifier.value = _duplicateProgress;
  }

  Future<void> _scanDuplicates() async {
    if (_scanningDuplicates) return;
    final generation = ++_duplicateGeneration;
    _scanningDuplicates = true;
    _duplicateGroups = <List<String>>[];
    _setDuplicateProgress(0);
    _markQueueDirty(
      invalidateTaskSummary: false,
      invalidateAlbumCaches: false,
    );
    _organizeRevisionNotifier.value++;

    // Video thumbnail extraction is much slower and has its own smart view;
    // this task is specifically for similar photos.
    final candidates =
        unsortedAssets.where((asset) => asset.isImage).toList(growable: false);
    final hashes = <String, int>{};
    final pending = <GalleryAsset>[];
    for (final asset in candidates) {
      final cached = _duplicateHashCache[asset.id];
      if (cached != null) {
        hashes[asset.id] = cached;
      } else {
        pending.add(asset);
      }
    }
    var processed = 0;
    try {
      for (var start = 0;
          start < pending.length;
          start += _duplicateHashBatchSize) {
        final batch = pending.sublist(
          start,
          math.min(start + _duplicateHashBatchSize, pending.length),
        );
        final validBytes = <Uint8List>[];
        final validIds = <String>[];
        for (var sub = 0;
            sub < batch.length;
            sub += _duplicateThumbnailConcurrency) {
          final chunk = batch.sublist(
            sub,
            math.min(
              sub + _duplicateThumbnailConcurrency,
              batch.length,
            ),
          );
          final bytes = await Future.wait(
            chunk.map((asset) => gallery.thumbnailBytes(asset, size: 64)),
          );
          for (var i = 0; i < chunk.length; i++) {
            final data = bytes[i];
            if (data != null && data.isNotEmpty) {
              validBytes.add(data);
              validIds.add(chunk[i].id);
            }
          }
          processed += chunk.length;
          if (generation == _duplicateGeneration) {
            _setDuplicateProgress(
              pending.isEmpty ? 0.95 : 0.9 * processed / pending.length,
            );
          }
        }
        if (validBytes.isNotEmpty) {
          final batchHashes = await computeDHashBatchAsync(validBytes);
          for (var i = 0; i < validIds.length && i < batchHashes.length; i++) {
            final id = validIds[i];
            final hash = batchHashes[i];
            hashes[id] = hash;
            _duplicateHashCache[id] = hash;
          }
        }
      }
      if (generation == _duplicateGeneration) {
        _setDuplicateProgress(0.95);
      }
      final orderedIds =
          candidates.map((asset) => asset.id).toList(growable: false);
      final groups = await groupDuplicateHashesAsync(orderedIds, hashes);
      if (generation == _duplicateGeneration) {
        _duplicateGroups = groups;
        _duplicatesDirty = false;
      }
    } catch (_) {
      if (generation == _duplicateGeneration) {
        _duplicateGroups = <List<String>>[];
        _duplicatesDirty = false;
      }
    } finally {
      if (generation == _duplicateGeneration) {
        _scanningDuplicates = false;
        _duplicatesScanned = true;
        _setDuplicateProgress(1);
        _markQueueDirty(
          invalidateTaskSummary: false,
          invalidateAlbumCaches: false,
        );
        _organizeRevisionNotifier.value++;
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Queue construction
  // ---------------------------------------------------------------------------

  void _markQueueDirty({
    bool invalidateTaskSummary = true,
    bool invalidateAlbumCaches = true,
  }) {
    _queueDirty = true;
    _cachedQueue = null;
    _cachedUnsorted = null;
    if (invalidateTaskSummary) _taskPickerSummary = null;
    if (invalidateAlbumCaches) _invalidateAlbumCaches();
  }

  void _ensureQueueBuilt() {
    if (_queueDirty || _cachedQueue == null) {
      _cachedQueue = _buildQueue();
      _queueDirty = false;
    }
  }

  List<GalleryAsset> _buildQueue() {
    final base = <GalleryAsset>[];
    for (final asset in _assets) {
      if (_pendingDeleteSet.contains(asset.id)) continue;
      if (isFavorite(asset)) continue;
      if (albumIdOfAsset(asset) != null) continue;
      base.add(asset);
    }
    base.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _cachedUnsorted = base;

    final now = _now();
    switch (_task) {
      case OrganizeTask.unsorted:
        return base;
      case OrganizeTask.recent:
        final cutoff = now.subtract(_recentWindow);
        return base
            .where((asset) => !asset.createdAt.isBefore(cutoff))
            .toList();
      case OrganizeTask.screenshots:
        return base.where((asset) => asset.isScreenshot).toList();
      case OrganizeTask.videos:
        return base.where((asset) => asset.isVideo).toList();
      case OrganizeTask.longVideos:
        return base
            .where(
              (asset) =>
                  asset.isVideo &&
                  asset.duration.inSeconds >= _longVideoSeconds,
            )
            .toList();
      case OrganizeTask.onThisDay:
        return base
            .where(
              (asset) =>
                  asset.createdAt.month == now.month &&
                  asset.createdAt.day == now.day,
            )
            .toList();
      case OrganizeTask.month:
        final month = _taskMonth;
        if (month == null) return const <GalleryAsset>[];
        return base
            .where(
              (asset) =>
                  asset.createdAt.year == month.year &&
                  asset.createdAt.month == month.month,
            )
            .toList();
      case OrganizeTask.folder:
        final path = _taskFolderPath;
        if (path == null || path.isEmpty) return const <GalleryAsset>[];
        return base.where((asset) => asset.albumPath == path).toList();
      case OrganizeTask.duplicates:
        if (_scanningDuplicates) return const <GalleryAsset>[];
        final byId = <String, GalleryAsset>{
          for (final asset in base) asset.id: asset,
        };
        final result = <GalleryAsset>[];
        for (final group in _duplicateGroups) {
          final members = <GalleryAsset>[];
          for (final id in group) {
            final asset = byId[id];
            if (asset != null) members.add(asset);
          }
          if (members.length < 2) continue;
          members.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          result.addAll(members);
        }
        return result;
    }
  }

  // ---------------------------------------------------------------------------
  // Organizing actions
  // ---------------------------------------------------------------------------

  void _pushUndo(UndoEntry entry) {
    _undoStack.add(entry);
    if (_undoStack.length > _maxUndo) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> trashCurrent() async {
    final asset = currentAsset;
    if (asset == null) return;
    if (_pendingDeleteSet.add(asset.id)) {
      _pendingDeleteIds.add(asset.id);
    }
    _pushUndo(UndoEntry(type: UndoType.trash, assetId: asset.id));
    _markQueueDirty();
    notifyListeners();
    await _persist();
  }

  Future<void> favoriteCurrent() async {
    final asset = currentAsset;
    if (asset == null) return;
    _localFavoriteIds.add(asset.id);
    _pushUndo(UndoEntry(type: UndoType.favorite, assetId: asset.id));
    _markQueueDirty();
    notifyListeners();
    try {
      await gallery.setFavorite(asset, true);
    } catch (_) {
      // The local favorite is still honoured; the next refresh re-syncs it.
    }
    await _persist();
  }

  Future<void> moveCurrentToAlbum(String albumId) async {
    final asset = currentAsset;
    final album = albumById(albumId);
    if (asset == null || album == null) return;
    _pendingMoves[asset.id] = albumId;
    _pushUndo(
      UndoEntry(type: UndoType.move, assetId: asset.id, albumId: albumId),
    );
    _markQueueDirty();
    notifyListeners();
    await _persist();
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    final entry = _undoStack.removeLast();
    final asset = _assetById[entry.assetId];
    switch (entry.type) {
      case UndoType.trash:
        _pendingDeleteIds.remove(entry.assetId);
        _pendingDeleteSet.remove(entry.assetId);
      case UndoType.favorite:
        _localFavoriteIds.remove(entry.assetId);
      case UndoType.move:
        _pendingMoves.remove(entry.assetId);
    }
    _markQueueDirty();
    final items = _buildQueue();
    final restoredIndex = items.indexWhere((item) => item.id == entry.assetId);
    if (restoredIndex >= 0) _index = restoredIndex;
    if (_index >= items.length && items.isNotEmpty) _index = items.length - 1;
    notifyListeners();

    if (entry.type == UndoType.favorite && asset != null) {
      try {
        await gallery.setFavorite(asset, false);
      } catch (_) {
        // Local state is authoritative for the UI even when MediaStore says no.
      }
    }
    await _persist();
  }

  Future<void> discardPendingChanges() async {
    _pendingMoves.clear();
    _pendingDeleteIds.clear();
    _pendingDeleteSet.clear();
    _undoStack.clear();
    _markQueueDirty();
    notifyListeners();
    await _persist();
  }

  Future<void> recoverAllTrash() async {
    _pendingDeleteIds.clear();
    _pendingDeleteSet.clear();
    _undoStack.removeWhere((entry) => entry.type == UndoType.trash);
    _markQueueDirty();
    notifyListeners();
    await _persist();
  }

  Future<void> recoverTrashAsset(String assetId) async {
    if (!_pendingDeleteSet.remove(assetId)) return;
    _pendingDeleteIds.remove(assetId);
    _undoStack.removeWhere(
      (entry) => entry.type == UndoType.trash && entry.assetId == assetId,
    );
    _markQueueDirty();
    final items = _buildQueue();
    final index = items.indexWhere((asset) => asset.id == assetId);
    if (index >= 0 && _task == OrganizeTask.unsorted) _index = index;
    notifyListeners();
    await _persist();
  }

  /// Permanently deletes photos.  Used by Trash and the photo viewer.
  Future<List<String>> deleteAssetsNow(List<String> ids) async {
    if (ids.isEmpty) return const <String>[];
    final deleted = await gallery.deleteAssets(ids);
    if (deleted.isEmpty) return deleted;
    final deletedSet = deleted.toSet();
    _pendingDeleteIds.removeWhere(deletedSet.contains);
    _pendingDeleteSet.removeAll(deletedSet);
    _pendingMoves.removeWhere((id, _) => deletedSet.contains(id));
    _localFavoriteIds.removeAll(deletedSet);
    _localMembership.removeWhere((id, _) => deletedSet.contains(id));
    _undoStack.removeWhere((entry) => deletedSet.contains(entry.assetId));
    _sizeFutures.removeWhere((id, _) => deletedSet.contains(id));
    _markQueueDirty();
    notifyListeners();
    await loadLibrary();
    return deleted;
  }

  Future<ApplyResult> applyPendingChanges() async {
    if (_applying) {
      return ApplyResult(
        moved: 0,
        deleted: 0,
        remainingMoves: _pendingMoves.length,
        remainingDeletes: _pendingDeleteIds.length,
        hadError: true,
      );
    }
    _applying = true;
    notifyListeners();
    var moved = 0;
    var deletedCount = 0;
    var hadError = false;
    try {
      // Group linked moves by album so Android only asks once per destination.
      final linkedMoves = <String, List<GalleryAsset>>{};
      final commitIds = <String>[];
      for (final entry in _pendingMoves.entries) {
        if (_pendingDeleteSet.contains(entry.key)) {
          // Deletion wins if an asset somehow has both operations pending.
          continue;
        }
        final album = albumById(entry.value);
        if (album == null) {
          hadError = true;
          continue;
        }
        if (album.linkedToGallery) {
          linkedMoves
              .putIfAbsent(album.id, () => <GalleryAsset>[])
              .add(_assetById[entry.key]!);
        } else {
          commitIds.add(entry.key);
        }
      }
      // Remove moves for assets that are being deleted.
      _pendingMoves.removeWhere((id, _) => _pendingDeleteSet.contains(id));

      for (final entry in linkedMoves.entries) {
        final album = albumById(entry.key);
        final assets = entry.value;
        if (album == null || album.relativePath == null || assets.isEmpty) {
          hadError = true;
          continue;
        }
        final ok = await gallery.moveAssetsToPath(assets, album.relativePath!);
        if (ok) {
          for (final asset in assets) {
            _pendingMoves.remove(asset.id);
            _localMembership.remove(asset.id);
            moved++;
          }
        } else {
          hadError = true;
        }
      }
      for (final id in commitIds) {
        final albumId = _pendingMoves.remove(id);
        final album = albumId == null ? null : albumById(albumId);
        if (album != null && !album.linkedToGallery) {
          _localMembership[id] = album.id;
          moved++;
        }
      }

      if (_pendingDeleteIds.isNotEmpty) {
        final requested = List<String>.from(_pendingDeleteIds);
        final actuallyDeleted = await gallery.deleteAssets(requested);
        final deletedSet = actuallyDeleted.toSet();
        _pendingDeleteIds.removeWhere(deletedSet.contains);
        _pendingDeleteSet.removeAll(deletedSet);
        _pendingMoves.removeWhere((id, _) => deletedSet.contains(id));
        _localFavoriteIds.removeAll(deletedSet);
        _localMembership.removeWhere((id, _) => deletedSet.contains(id));
        deletedCount = deletedSet.length;
        if (actuallyDeleted.length < requested.length) hadError = true;
      }

      if (moved > 0 || deletedCount > 0) {
        _undoStack.clear();
      }
      _markQueueDirty();
      notifyListeners();
      await loadLibrary();
    } catch (error) {
      hadError = true;
      _lastError = error.toString();
    } finally {
      _applying = false;
      _markQueueDirty();
      notifyListeners();
      await _persist();
    }
    return ApplyResult(
      moved: moved,
      deleted: deletedCount,
      remainingMoves: _pendingMoves.length,
      remainingDeletes: _pendingDeleteIds.length,
      hadError: hadError,
    );
  }

  // ---------------------------------------------------------------------------
  // Favorites and viewer actions
  // ---------------------------------------------------------------------------

  Future<void> toggleFavorite(GalleryAsset asset) async {
    final next = !isFavorite(asset);
    if (next) {
      _localFavoriteIds.add(asset.id);
    } else {
      _localFavoriteIds.remove(asset.id);
    }
    _markQueueDirty();
    notifyListeners();
    try {
      await gallery.setFavorite(asset, next);
    } catch (_) {
      // Keep the local UI responsive; a refresh will re-sync if possible.
    }
    await _persist();
  }

  Future<bool> moveAssetImmediately(
    GalleryAsset asset,
    String targetAlbumId,
  ) async {
    final album = albumById(targetAlbumId);
    if (album == null) return false;
    if (albumIdOfAsset(asset) == album.id) return false;
    if (album.linkedToGallery) {
      final path = album.relativePath;
      if (path == null) return false;
      final ok = await gallery.moveAssetsToPath(<GalleryAsset>[asset], path);
      if (!ok) return false;
      _pendingMoves.remove(asset.id);
      _localMembership.remove(asset.id);
      _markQueueDirty();
      notifyListeners();
      await loadLibrary();
      return true;
    }
    _pendingMoves.remove(asset.id);
    _localMembership[asset.id] = album.id;
    _markQueueDirty();
    notifyListeners();
    await _persist();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Albums
  // ---------------------------------------------------------------------------

  Set<String> _linkedPaths() {
    return <String>{
      for (final album in _albums)
        if (album.linkedToGallery && album.normalizedPath != null)
          album.normalizedPath!,
    };
  }

  String _newAlbumId() =>
      'album_${_now().microsecondsSinceEpoch}_${_albumSequence++}';

  static String _sanitizeFolderName(String value) {
    var name = value.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_').trim();
    name = name.replaceAll(RegExp(r'[. ]+$'), '');
    if (name.isEmpty) return 'Album';
    if (name.length > 80) name = name.substring(0, 80).trim();
    return name;
  }

  Set<String> _reservedPaths({String? excludingAlbumId}) {
    final result = <String>{};
    for (final album in _albums) {
      if (album.id == excludingAlbumId) continue;
      final path = album.normalizedPath;
      if (album.linkedToGallery && path != null) result.add(path.toLowerCase());
    }
    for (final album in _deviceAlbums) {
      final path = album.relativePath;
      if (path.isNotEmpty) result.add(path.toLowerCase());
    }
    return result;
  }

  String _uniqueLinkedPath(String name, String parent) {
    final base = _sanitizeFolderName(name);
    final reserved = _reservedPaths();
    var suffix = 1;
    while (true) {
      final folder = suffix == 1 ? base : '$base (${suffix - 1})';
      final candidate = normalizeRelativePath('$parent$folder');
      if (!reserved.contains(candidate.toLowerCase())) return candidate;
      suffix++;
    }
  }

  ManagedAlbum? createAlbum({
    required String name,
    bool linkToGallery = true,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final path =
        linkToGallery ? _uniqueLinkedPath(trimmed, 'Pictures/SweepBox/') : null;
    final album = ManagedAlbum(
      id: _newAlbumId(),
      name: trimmed,
      relativePath: path,
      linkedToGallery: linkToGallery,
      createdAt: _now(),
    );
    _albums.add(album);
    _markQueueDirty();
    notifyListeners();
    unawaited(_persist());
    return album;
  }

  ManagedAlbum? importDeviceAlbum(DeviceAlbum device) {
    final path = normalizeRelativePath(device.relativePath);
    if (path.isEmpty) return null;
    if (_albums.any(
        (album) => album.linkedToGallery && album.normalizedPath == path)) {
      return null;
    }
    final album = ManagedAlbum(
      id: _newAlbumId(),
      name: device.name,
      relativePath: path,
      linkedToGallery: true,
      createdAt: _now(),
      fromGallery: true,
      coverAssetId: device.cover?.id,
    );
    _albums.add(album);
    // Photos in this folder now belong to the newly imported album.  Remove
    // conflicting immediate assignments from local-only albums.
    final pathAssetIds = _assets
        .where((asset) => asset.albumPath == path)
        .map((asset) => asset.id)
        .toSet();
    _localMembership
        .removeWhere((assetId, _) => pathAssetIds.contains(assetId));
    _markQueueDirty();
    notifyListeners();
    unawaited(_persist());
    return album;
  }

  bool removeAlbum(String albumId) {
    final album = albumById(albumId);
    if (album == null) return false;
    _albums.removeWhere((item) => item.id == albumId);
    _pendingMoves.removeWhere((_, id) => id == albumId);
    _localMembership.removeWhere((_, id) => id == albumId);
    _undoStack.removeWhere(
      (entry) => entry.type == UndoType.move && entry.albumId == albumId,
    );
    _markQueueDirty();
    notifyListeners();
    unawaited(_persist());
    return true;
  }

  String _renamedPath(ManagedAlbum album, String newName) {
    final current = album.normalizedPath ?? '';
    final segments =
        current.split('/').where((segment) => segment.isNotEmpty).toList();
    String parent = 'Pictures/SweepBox/';
    if (segments.length >= 2) {
      parent = '${segments.sublist(0, segments.length - 1).join('/')}/';
    }
    final reserved = _reservedPaths(excludingAlbumId: album.id);
    final base = _sanitizeFolderName(newName);
    var suffix = 1;
    while (true) {
      final folder = suffix == 1 ? base : '$base (${suffix - 1})';
      final candidate = normalizeRelativePath('$parent$folder');
      if (!reserved.contains(candidate.toLowerCase())) return candidate;
      suffix++;
    }
  }

  Future<bool> renameAlbum(
    String albumId,
    String newName, {
    bool renameInGallery = true,
  }) async {
    final album = albumById(albumId);
    final name = newName.trim();
    if (album == null || name.isEmpty) return false;
    if (album.linkedToGallery && renameInGallery) {
      final currentPath = album.normalizedPath;
      final newPath = _renamedPath(album, name);
      if (newPath != currentPath) {
        final oldAssets = currentPath == null
            ? const <GalleryAsset>[]
            : _assets
                .where((asset) => asset.albumPath == currentPath)
                .toList(growable: false);
        if (oldAssets.isNotEmpty) {
          final ok = await gallery.moveAssetsToPath(oldAssets, newPath);
          if (!ok) return false;
        }
        album
          ..name = name
          ..relativePath = newPath;
        _markQueueDirty();
        notifyListeners();
        await loadLibrary();
        await _persist();
        return true;
      }
    }
    album.name = name;
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> setAlbumPinned(String albumId, bool pinned) async {
    final album = albumById(albumId);
    if (album == null) return;
    album.pinned = pinned;
    notifyListeners();
    await _persist();
  }

  Future<void> setAlbumSort(String albumId, AlbumSort sort) async {
    final album = albumById(albumId);
    if (album == null) return;
    album.sort = sort;
    _albumMembersCache = null;
    notifyListeners();
    await _persist();
  }

  // ---------------------------------------------------------------------------
  // Persistence
  // ---------------------------------------------------------------------------

  Future<void> _loadState() async {
    String? raw;
    try {
      raw = await store.getString(kAppStateKey);
    } catch (_) {
      raw = null;
    }
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final data = decoded;
      _onboardingDone = data['onboardingDone'] == true;
      _premium = data['premium'] == true;
      _remindersEnabled = data['reminders'] != false;
      final language = data['language'];
      _languagePreference =
          language == 'en' || language == 'zh' ? language as String : 'system';
      languagePreferenceNotifier.value = _languagePreference;
      final favoriteList = data['favoriteIds'];
      if (favoriteList is List) {
        _localFavoriteIds.addAll(favoriteList.whereType<String>());
      }
      final albumList = data['albums'];
      if (albumList is List) {
        _albums = albumList
            .whereType<Map>()
            .map(
              (album) => ManagedAlbum.fromJson(
                Map<String, Object?>.from(album),
              ),
            )
            .toList();
      }
      final membership = data['localMembership'];
      if (membership is Map) {
        membership.forEach((key, value) {
          if (key is String && value is String) {
            _localMembership[key] = value;
          }
        });
      }
      final pendingMoves = data['pendingMoves'];
      if (pendingMoves is Map) {
        pendingMoves.forEach((key, value) {
          if (key is String && value is String) {
            _pendingMoves[key] = value;
          }
        });
      }
      final pendingDeletes = data['pendingDeletes'];
      if (pendingDeletes is List) {
        for (final id in pendingDeletes.whereType<String>()) {
          if (_pendingDeleteSet.add(id)) _pendingDeleteIds.add(id);
        }
      }
    } catch (_) {
      // Corrupt state should never prevent the user from opening SweepBox.
    }
  }

  Future<void> _persist() async {
    final data = <String, Object?>{
      'version': 1,
      'onboardingDone': _onboardingDone,
      'premium': _premium,
      'reminders': _remindersEnabled,
      'language': _languagePreference,
      'favoriteIds': _localFavoriteIds.toList(),
      'albums': _albums.map((album) => album.toJson()).toList(),
      'localMembership': _localMembership,
      'pendingMoves': _pendingMoves,
      'pendingDeletes': _pendingDeleteIds,
    };
    try {
      await store.setString(kAppStateKey, jsonEncode(data));
    } catch (_) {
      // Storage failure is surfaced only through behavior; never crash the UI.
    }
  }

  // ---------------------------------------------------------------------------
  // Convenience for tests and callers
  // ---------------------------------------------------------------------------

  /// Rebuilds the queue and notifies listeners.  Useful after tests mutate
  /// time-dependent inputs.
  void rebuildQueue() {
    _markQueueDirty();
    notifyListeners();
  }

  /// Notifies widgets after external state changes initiated by the UI.
  void refreshUi() {
    notifyListeners();
  }

  @override
  void dispose() {
    languagePreferenceNotifier.dispose();
    duplicateProgressNotifier.dispose();
    _organizeRevisionNotifier.dispose();
    super.dispose();
  }
}
