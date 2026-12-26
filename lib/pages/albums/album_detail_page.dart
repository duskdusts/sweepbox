import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../viewer/photo_viewer_page.dart';
import 'album_dialogs.dart';

class AlbumDetailPage extends StatelessWidget {
  const AlbumDetailPage({super.key, required this.albumId});

  final String albumId;

  Future<void> _openAlbumMenu(
    BuildContext context,
    ManagedAlbum album,
  ) async {
    final l = context.l;
    await showAppSheet<void>(
      context,
      (sheetContext) {
        Widget row({
          required IconData icon,
          required String title,
          required String subtitle,
          required VoidCallback onTap,
          Color? color,
        }) {
          return InkWell(
            onTap: onTap,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: color ?? AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w700,
                            color: color ?? AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(subtitle, style: AppText.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        void closeThen(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SheetGrabber(),
            SheetTitle(
              title: album.name,
              subtitle: l.tr('albumMenu'),
              trailing: const SheetCloseButton(),
            ),
            row(
              icon: Icons.drive_file_rename_outline_rounded,
              title: l.tr('albumMenuRename'),
              subtitle: l.tr('albumMenuRenameSubtitle'),
              onTap: () => closeThen(() => _rename(context, album)),
            ),
            row(
              icon: album.pinned
                  ? Icons.push_pin_rounded
                  : Icons.push_pin_outlined,
              title: l.tr(album.pinned ? 'unpinAlbum' : 'pinAlbum'),
              subtitle: l.tr('albumMenu'),
              onTap: () => closeThen(() => _togglePinned(context, album)),
            ),
            row(
              icon: Icons.sort_rounded,
              title: l.tr('albumMenuSort'),
              subtitle: l.tr('albumSortTitle'),
              onTap: () => closeThen(() => _showSortSheet(context, album)),
            ),
            row(
              icon: Icons.delete_outline_rounded,
              title: l.tr('albumMenuRemove'),
              subtitle: l.tr('albumMenuRemoveSubtitle'),
              color: AppColors.dangerText,
              onTap: () => closeThen(() => _remove(context, album)),
            ),
            const SizedBox(height: 18),
          ],
        );
      },
    );
  }

  Future<void> _rename(BuildContext context, ManagedAlbum album) async {
    final l = context.l;
    final changed = await showRenameAlbumDialog(context, album);
    if (!context.mounted || !changed) return;
    showAppSnackBar(context, l.tr('albumRenamed'));
  }

  Future<void> _togglePinned(
    BuildContext context,
    ManagedAlbum album,
  ) async {
    final l = context.l;
    final next = !album.pinned;
    await context.app.setAlbumPinned(album.id, next);
    if (!context.mounted) return;
    showAppSnackBar(context, l.tr(next ? 'albumPinned' : 'albumUnpinned'));
  }

  Future<void> _showSortSheet(
    BuildContext context,
    ManagedAlbum album,
  ) async {
    final l = context.l;
    final labels = <AlbumSort, String>{
      AlbumSort.newest: l.tr('sortNewest'),
      AlbumSort.oldest: l.tr('sortOldest'),
      AlbumSort.name: l.tr('sortName'),
    };
    await showAppSheet<void>(
      context,
      (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SheetGrabber(),
            SheetTitle(
              title: l.tr('albumSortTitle'),
              trailing: const SheetCloseButton(),
            ),
            for (final entry in labels.entries)
              InkWell(
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.app.setAlbumSort(album.id, entry.key);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 15,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          entry.value,
                          style: AppText.body.copyWith(
                            fontWeight: entry.key == album.sort
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      Icon(
                        entry.key == album.sort
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 22,
                        color: entry.key == album.sort
                            ? AppColors.text
                            : AppColors.dim,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Future<void> _remove(BuildContext context, ManagedAlbum album) async {
    final l = context.l;
    final controller = context.app;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.tr('albumRemoveTitle'),
      message: l.tr(
        album.linkedToGallery
            ? 'albumRemoveDescription'
            : 'albumRemoveDescriptionVirtual',
      ),
      confirmLabel: l.tr('albumRemoveButton'),
      cancelLabel: l.tr('cancel'),
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final removed = controller.removeAlbum(album.id);
    if (!removed || !context.mounted) return;
    showAppSnackBar(context, l.tr('albumRemoved'));
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final album = controller.albumById(albumId);
    if (album == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: <Widget>[
                    CircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              const Expanded(
                child: EmptyState(
                  icon: Icons.photo_album_rounded,
                  title: 'Album not found',
                  message: '',
                ),
              ),
            ],
          ),
        ),
      );
    }
    final assets = controller.assetsForAlbum(album.id);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
              child: Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: l.tr('back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                album.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: AppText.pageTitle.copyWith(fontSize: 21),
                              ),
                            ),
                            if (album.pinned) ...<Widget>[
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.push_pin_rounded,
                                size: 15,
                                color: AppColors.muted,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.tr(
                            'photoCount',
                            <String, Object?>{'count': assets.length},
                          ),
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.more_horiz_rounded,
                    tooltip: l.tr('albumMenu'),
                    onPressed: () => _openAlbumMenu(context, album),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: assets.isEmpty
                  ? EmptyState(
                      icon: Icons.collections_rounded,
                      title: l.tr('albumEmptyTitle'),
                      message: l.tr('albumEmptyBody'),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(3, 4, 3, 24),
                      physics: const AlwaysScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 3,
                        crossAxisSpacing: 3,
                      ),
                      itemCount: assets.length,
                      itemBuilder: (context, index) {
                        final asset = assets[index];
                        return PhotoTile(
                          asset: asset,
                          thumbnailSize: 320,
                          borderRadius: BorderRadius.circular(3),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => PhotoViewerPage(
                                  assets: assets,
                                  initialIndex: index,
                                  currentAlbumId: album.id,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
