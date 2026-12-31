import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../albums/album_dialogs.dart';
import '../viewer/photo_viewer_page.dart';
import 'organize_photo_card.dart';
import 'organize_sheets.dart';
import 'trash_page.dart';

class OrganizePage extends StatefulWidget {
  const OrganizePage({super.key, this.onOpenPhotos});

  /// Switches the main shell to the Photos tab.
  final VoidCallback? onOpenPhotos;

  @override
  State<OrganizePage> createState() => _OrganizePageState();
}

class _OrganizePageState extends State<OrganizePage> {
  Future<void> _openTrash() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const TrashPage()),
    );
  }

  Future<void> _openFullscreen(GalleryAsset asset) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerPage(
          assets: <GalleryAsset>[asset],
          initialIndex: 0,
        ),
      ),
    );
  }

  Future<void> _moveCurrentToAlbum() async {
    final controller = context.app;
    final l = context.l;
    final album = await pickOrCreateTargetAlbum(context);
    if (!mounted || album == null) return;
    await controller.moveCurrentToAlbum(album.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      l.tr('movedToAlbum', <String, Object?>{'name': album.name}),
    );
  }

  Future<void> _createAlbumAndMove() async {
    final controller = context.app;
    final l = context.l;
    final album = await showCreateAlbumDialog(context, fromOrganizer: true);
    if (!mounted || album == null) return;
    await controller.moveCurrentToAlbum(album.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      l.tr('movedToAlbum', <String, Object?>{'name': album.name}),
    );
  }

  Future<void> _sortCurrentTo(GalleryAsset asset, ManagedAlbum album) async {
    final controller = context.app;
    hapticLight();
    await controller.moveCurrentToAlbum(album.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      context.l.tr('movedToAlbum', <String, Object?>{'name': album.name}),
    );
  }

  Future<void> _trashCurrent() async {
    final controller = context.app;
    await controller.trashCurrent();
    if (!mounted) return;
    showAppSnackBar(
      context,
      context.l.tr('movedToTrash'),
      actionLabel: context.l.tr('undo'),
      onAction: () => controller.undo(),
    );
  }

  Future<void> _favoriteCurrent() async {
    final controller = context.app;
    await controller.favoriteCurrent();
    if (!mounted) return;
    showAppSnackBar(context, context.l.tr('addedToFavorites'));
  }

  Future<void> _openActions(GalleryAsset asset) async {
    final controller = context.app;
    await showOrganizePhotoActionsSheet(
      context,
      asset: asset,
      favorite: controller.isFavorite(asset),
      onView: () => unawaited(_openFullscreen(asset)),
      onMove: _moveCurrentToAlbum,
      onFavorite: _favoriteCurrent,
      onShare: () => sharePhotoAsset(context, asset),
      onTrash: _trashCurrent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.app;
    final l = context.l;
    return ValueListenableBuilder<int>(
      valueListenable: controller.organizeRevisionListenable,
      builder: (context, revision, _) {
        final asset = controller.currentAsset;
        return ColoredBox(
          color: AppColors.black,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                _OrganizeHeader(
                  controller: controller,
                  l: l,
                  title: _taskTitle(controller, l),
                  asset: asset,
                  onOpenTaskPicker: () => showTaskPickerSheet(context),
                  onTrash: _openTrash,
                  onUndo: controller.canUndo
                      ? () => unawaited(controller.undo())
                      : null,
                ),
                const SizedBox(height: 6),
                _ProgressLine(progress: controller.organizeProgress),
                if (controller.limitedAccess)
                  _LimitedAccessBanner(
                    onManage: () => unawaited(controller.manageLimitedAccess()),
                  ),
                if (controller.hasPendingChanges)
                  _PendingStrip(
                    count: controller.pendingChangeCount,
                    onApply: () => showApplyChangesSheet(context),
                    onDiscard: () => showDiscardChangesSheet(context),
                  ),
                Expanded(
                  child: _buildBody(context, controller, l),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    dynamic controller,
    AppLocalizations l,
  ) {
    final app = context.app;
    if (app.loadingLibrary && app.assetCount == 0) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(height: 16),
            Text(l.tr('loading'), style: AppText.bodyMuted),
          ],
        ),
      );
    }
    if (app.assetCount == 0) {
      if (app.lastError != null) {
        return EmptyState(
          icon: Icons.error_outline_rounded,
          title: l.tr('libraryLoadError'),
          message: app.lastError!,
          actionLabel: l.tr('retry'),
          onAction: app.refreshPermissionAndLibrary,
          secondaryActionLabel: l.tr('openSettings'),
          onSecondaryAction: app.openSystemSettings,
        );
      }
      if (app.limitedAccess) {
        return EmptyState(
          icon: Icons.photo_library_outlined,
          title: l.tr('accessLimitedTitle'),
          message: l.tr('accessLimitedBody'),
          actionLabel: l.tr('onboardManageAccess'),
          onAction: app.manageLimitedAccess,
          secondaryActionLabel: l.tr('openSettings'),
          onSecondaryAction: app.openSystemSettings,
        );
      }
      return EmptyState(
        icon: Icons.photo_library_rounded,
        title: l.tr('libraryEmptyTitle'),
        message: l.tr('libraryEmptyBody'),
        actionLabel: l.tr('refresh'),
        onAction: app.refreshPermissionAndLibrary,
      );
    }
    if (app.currentTask == OrganizeTask.duplicates && app.scanningDuplicates) {
      return Center(
        child: ValueListenableBuilder<double>(
          valueListenable: app.duplicateProgressListenable,
          builder: (context, progress, _) {
            final percent = (progress * 100).round().clamp(0, 100);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
                const SizedBox(height: 22),
                Text(
                  l.tr('organizeScanningTitle'),
                  style: AppText.pageTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 8),
                Text(
                  l.tr(
                    'organizeScanProgress',
                    <String, Object?>{'percent': '$percent'},
                  ),
                  style: AppText.caption,
                ),
              ],
            );
          },
        ),
      );
    }

    final asset = app.currentAsset;
    if (asset == null) {
      return _buildEmptyState(context, app, l);
    }

    return Column(
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: OrganizePhotoCard(
              key: ValueKey<String>(asset.id),
              asset: asset,
              canBrowse: app.queueLength > 1,
              onTrash: _trashCurrent,
              onFavorite: _favoriteCurrent,
              onNext: () async => app.nextPhoto(),
              onPrevious: () async => app.previousPhoto(),
              onLongPress: () => _openActions(asset),
              onOpenFullscreen: () => _openFullscreen(asset),
            ),
          ),
        ),
        _AlbumSortBar(
          controller: app,
          onCreateAlbum: _createAlbumAndMove,
          onSelect: (album) => _sortCurrentTo(asset, album),
        ),
      ],
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    dynamic controller,
    AppLocalizations l,
  ) {
    final app = context.app;
    final task = app.currentTask;
    if (task == OrganizeTask.unsorted) {
      return _FinishedState(
        controller: app,
        onApply: () => showApplyChangesSheet(context),
        onOpenPhotos: widget.onOpenPhotos,
      );
    }
    final (icon, title, message) = switch (task) {
      OrganizeTask.duplicates => (
          Icons.copy_all_rounded,
          l.tr('organizeNoDuplicatesTitle'),
          l.tr('organizeNoDuplicatesBody'),
        ),
      OrganizeTask.videos => (
          Icons.videocam_rounded,
          l.tr('organizeNoVideosTitle'),
          l.tr('organizeNoVideosBody'),
        ),
      OrganizeTask.longVideos => (
          Icons.movie_filter_rounded,
          l.tr('organizeNoLongVideosTitle'),
          l.tr('organizeNoLongVideosBody'),
        ),
      OrganizeTask.screenshots => (
          Icons.screenshot_rounded,
          l.tr('organizeNoScreenshotsTitle'),
          l.tr('organizeNoScreenshotsBody'),
        ),
      OrganizeTask.onThisDay => (
          Icons.history_rounded,
          l.tr('organizeNoOnThisDayTitle'),
          l.tr('organizeNoOnThisDayBody'),
        ),
      OrganizeTask.recent => (
          Icons.schedule_rounded,
          l.tr('organizeNoRecentTitle'),
          l.tr('organizeNoRecentBody'),
        ),
      OrganizeTask.folder => (
          Icons.folder_rounded,
          l.tr('organizeNoFolderTitle'),
          l.tr('organizeNoFolderBody'),
        ),
      OrganizeTask.unsorted || OrganizeTask.month => (
          Icons.inbox_rounded,
          l.tr('organizeTaskEmptyTitle'),
          l.tr('organizeTaskEmptyBody'),
        ),
    };
    return EmptyState(
      icon: icon,
      title: title,
      message: message,
      actionLabel: l.tr('organizeTaskEmptyAction'),
      onAction: () => app.setTask(OrganizeTask.unsorted),
    );
  }
}

class _OrganizeHeader extends StatelessWidget {
  const _OrganizeHeader({
    required this.controller,
    required this.l,
    required this.title,
    required this.asset,
    required this.onOpenTaskPicker,
    required this.onTrash,
    required this.onUndo,
  });

  final dynamic controller;
  final AppLocalizations l;
  final String title;
  final GalleryAsset? asset;
  final VoidCallback onOpenTaskPicker;
  final VoidCallback onTrash;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: SizedBox(
        height: 54,
        child: Row(
          children: <Widget>[
            CircleIconButton(
              icon: Icons.undo_rounded,
              tooltip: l.tr('undo'),
              onPressed: onUndo,
            ),
            Expanded(
              child: InkWell(
                onTap: onOpenTaskPicker,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.headerSmall.copyWith(
                                fontSize: 17.5,
                                letterSpacing: l.isChinese ? 1.0 : 2.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                      if (asset != null) ...<Widget>[
                        const SizedBox(height: 3),
                        _AssetMeta(asset: asset!),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            CircleIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: l.tr('trash'),
              badge: controller.pendingDeleteCount > 0
                  ? '${controller.pendingDeleteCount}'
                  : null,
              onPressed: onTrash,
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetMeta extends StatelessWidget {
  const _AssetMeta({required this.asset});

  final GalleryAsset asset;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    return FutureBuilder<int?>(
      future: controller.fileSizeFor(asset),
      builder: (context, snapshot) {
        final size = formatFileSize(snapshot.data);
        final date = formatShortDate(asset.createdAt, zh: l.isChinese);
        final parts = <String>[
          if (size.isNotEmpty) size,
          if (asset.isVideo) formatDuration(asset.duration),
          date,
        ];
        return Text(
          parts.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.caption.copyWith(
            fontSize: 11.5,
            color: AppColors.muted,
          ),
        );
      },
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 2.5,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  const ColoredBox(color: AppColors.surfaceHigh),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      width: constraints.maxWidth * progress.clamp(0, 1),
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PendingStrip extends StatelessWidget {
  const _PendingStrip({
    required this.count,
    required this.onApply,
    required this.onDiscard,
  });

  final int count;
  final VoidCallback onApply;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              count == 1
                  ? l.tr('pendingChangeSingular')
                  : l.tr(
                      'pendingChangePlural',
                      <String, Object?>{'count': count},
                    ),
              style: AppText.sectionLabel.copyWith(
                color: AppColors.text,
                letterSpacing: 1.3,
                fontSize: 10.5,
              ),
            ),
          ),
          InkWell(
            onTap: onApply,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.text,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                l.tr('apply').toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: onDiscard,
            tooltip: l.tr('discard'),
            splashRadius: 20,
            iconSize: 19,
            color: AppColors.muted,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _LimitedAccessBanner extends StatelessWidget {
  const _LimitedAccessBanner({required this.onManage});

  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.lock_outline_rounded,
            size: 17,
            color: AppColors.muted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              l.tr('onboardPermissionsLimited'),
              style: AppText.caption.copyWith(
                color: AppColors.text,
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ),
          TextButton(
            onPressed: onManage,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.text,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(l.tr('onboardManageAccess')),
          ),
        ],
      ),
    );
  }
}

class _AlbumSortBar extends StatelessWidget {
  const _AlbumSortBar({
    required this.controller,
    required this.onCreateAlbum,
    required this.onSelect,
  });

  final dynamic controller;
  final VoidCallback onCreateAlbum;
  final ValueChanged<ManagedAlbum> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final albums = controller.albums as List<ManagedAlbum>;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            l.tr('sortToAlbum'),
            style: AppText.sectionLabel.copyWith(
              color: AppColors.muted,
              letterSpacing: l.isChinese ? 1.3 : 1.8,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: albums.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index == albums.length) {
                  return _NewAlbumChip(onTap: onCreateAlbum);
                }
                final album = albums[index];
                final cover = context.app.albumCover(album);
                return _AlbumChip(
                  album: album,
                  cover: cover,
                  onTap: () => onSelect(album),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumChip extends StatelessWidget {
  const _AlbumChip({
    required this.album,
    required this.cover,
    required this.onTap,
  });

  final ManagedAlbum album;
  final GalleryAsset? cover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      scale: 0.94,
      child: Container(
        height: 48,
        padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 38,
                height: 38,
                child: cover != null
                    ? MediaImage(
                        asset: cover!,
                        thumbnailSize: 160,
                        fit: BoxFit.cover,
                      )
                    : ColoredBox(
                        color: AppColors.surfaceHigh,
                        child: Icon(
                          album.linkedToGallery
                              ? Icons.photo_album_rounded
                              : Icons.collections_bookmark_rounded,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewAlbumChip extends StatelessWidget {
  const _NewAlbumChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return PressableScale(
      onTap: onTap,
      scale: 0.94,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.add_rounded, size: 20, color: AppColors.text),
            const SizedBox(width: 6),
            Text(
              l.tr('newAlbumDots'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinishedState extends StatelessWidget {
  const _FinishedState({
    required this.controller,
    required this.onApply,
    required this.onOpenPhotos,
  });

  final dynamic controller;
  final VoidCallback onApply;
  final VoidCallback? onOpenPhotos;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final pending = controller.pendingChangeCount as int;
    final moves = controller.pendingMoveCount as int;
    final deletes = controller.pendingDeleteCount as int;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 44,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              l.tr('organizeFinishedTitle'),
              style: AppText.display.copyWith(fontSize: 29),
            ),
            const SizedBox(height: 10),
            Text(
              l.tr('organizeFinishedNoMore'),
              textAlign: TextAlign.center,
              style: AppText.bodyMuted,
            ),
            if (pending > 0) ...<Widget>[
              const SizedBox(height: 24),
              Container(
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.sheet,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: <Widget>[
                    if (moves > 0)
                      _FinishedSummary(
                        text: l.tr(
                          'movedPhotosCount',
                          <String, Object?>{'count': moves},
                        ),
                      ),
                    if (deletes > 0)
                      _FinishedSummary(
                        text: l.tr(
                          'deletedPhotosCount',
                          <String, Object?>{'count': deletes},
                        ),
                      ),
                    const SizedBox(height: 3),
                    Text(
                      l.tr('organizeFinishedApplySubtitle'),
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 26),
            if (pending > 0)
              PillButton(
                label: l.tr(
                  'applyChangesCount',
                  <String, Object?>{'count': pending},
                ),
                expand: true,
                onPressed: onApply,
                height: 50,
              ),
            if (pending > 0) const SizedBox(height: 10),
            if (onOpenPhotos != null)
              PillButton(
                label: l.tr('organizeFinishedViewPhotos'),
                variant:
                    pending > 0 ? PillVariant.secondary : PillVariant.primary,
                expand: true,
                onPressed: onOpenPhotos,
                height: 50,
              ),
          ],
        ),
      ),
    );
  }
}

class _FinishedSummary extends StatelessWidget {
  const _FinishedSummary({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(text, style: AppText.bodyMuted.copyWith(color: AppColors.text)),
        ],
      ),
    );
  }
}

String _taskTitle(dynamic controller, AppLocalizations l) {
  final task = controller.currentTask as OrganizeTask;
  switch (task) {
    case OrganizeTask.unsorted:
      return l.tr('titleUnsorted');
    case OrganizeTask.recent:
      return l.tr('titleRecent');
    case OrganizeTask.screenshots:
      return l.tr('titleScreenshots');
    case OrganizeTask.duplicates:
      return l.tr('titleDuplicates');
    case OrganizeTask.videos:
      return l.tr('titleVideos');
    case OrganizeTask.longVideos:
      return l.tr('titleLongVideos');
    case OrganizeTask.onThisDay:
      return l.tr('titleOnThisDay');
    case OrganizeTask.month:
      final month = controller.taskMonth as DateTime?;
      if (month == null) return l.tr('titleUnsorted');
      final label = formatMonthYear(month, zh: l.isChinese);
      return l.isChinese ? label : label.toUpperCase();
    case OrganizeTask.folder:
      final path = controller.taskFolderPath as String?;
      if (path == null) return l.tr('titleUnsorted');
      final albums = controller.deviceAlbums as List<DeviceAlbum>;
      for (final album in albums) {
        if (album.relativePath == path) return album.name;
      }
      return path;
  }
}
