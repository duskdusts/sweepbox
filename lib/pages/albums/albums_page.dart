import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import 'album_detail_page.dart';
import 'album_dialogs.dart';

class AlbumsPage extends StatefulWidget {
  const AlbumsPage({super.key, this.onOpenFolder});

  /// Opens a system album folder directly in the Organize swipe view.
  final ValueChanged<String>? onOpenFolder;

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  int _segment = 0;

  Future<void> _openAddMenu() async {
    final l = context.l;
    await showAppSheet<void>(
      context,
      (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SheetGrabber(),
            SheetTitle(
              title: l.tr('addAlbum'),
              trailing: const SheetCloseButton(),
            ),
            _AddMenuRow(
              icon: Icons.add_photo_alternate_outlined,
              title: l.tr('createNewAlbum'),
              subtitle: l.tr('createNewAlbumSubtitle'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _createAlbum();
              },
            ),
            _AddMenuRow(
              icon: Icons.library_add_outlined,
              title: l.tr('importExistingAlbum'),
              subtitle: l.tr('importExistingAlbumSubtitle'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _importAlbum();
              },
            ),
            const SizedBox(height: 18),
          ],
        );
      },
    );
  }

  Future<void> _createAlbum() async {
    final l = context.l;
    final album = await showCreateAlbumDialog(context);
    if (!mounted || album == null) return;
    showAppSnackBar(context, l.tr('albumCreated'));
  }

  Future<void> _importAlbum({String? preselectId}) async {
    final l = context.l;
    final album = await showImportAlbumSheet(
      context,
      preselectAlbumId: preselectId,
    );
    if (!mounted || album == null) return;
    showAppSnackBar(context, l.tr('albumImportedToast'));
  }

  Future<void> _openAlbum(ManagedAlbum album) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AlbumDetailPage(albumId: album.id),
      ),
    );
  }

  Future<void> _refresh() => context.app.refreshPermissionAndLibrary();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final organized = controller.albums;
    final unorganized = controller.unmanagedDeviceAlbums;
    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
              child: Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: l.tr('refreshLibrary'),
                    onPressed: controller.loadingLibrary ? null : _refresh,
                  ),
                  Expanded(
                    child: Text(
                      l.tr('titleAlbums'),
                      textAlign: TextAlign.center,
                      style: AppText.headerSmall.copyWith(
                        fontSize: 20,
                        letterSpacing: l.isChinese ? 1.2 : 2.4,
                      ),
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.add_rounded,
                    tooltip: l.tr('addAlbum'),
                    onPressed: _openAddMenu,
                  ),
                ],
              ),
            ),
            _AlbumsSegmentTabs(
              labels: <String>[
                l.tr('organized'),
                l.tr('unorganized'),
              ],
              selected: _segment,
              onChanged: (value) => setState(() => _segment = value),
            ),
            Expanded(
              child: _segment == 0
                  ? _buildOrganized(context, l, organized)
                  : _buildUnorganized(context, l, unorganized),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrganized(
    BuildContext context,
    AppLocalizations l,
    List<ManagedAlbum> albums,
  ) {
    if (albums.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.text,
        backgroundColor: AppColors.sheet,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.55,
              child: EmptyState(
                icon: Icons.photo_album_rounded,
                title: l.tr('albumNoAlbumsTitle'),
                message: l.tr('albumNoAlbumsBody'),
                actionLabel: l.tr('createNewAlbum'),
                onAction: _createAlbum,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.text,
      backgroundColor: AppColors.sheet,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        itemCount: albums.length,
        separatorBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(left: 84),
          child: SectionDivider(),
        ),
        itemBuilder: (context, index) {
          final album = albums[index];
          final cover = context.app.albumCover(album);
          final count = context.app.assetsInAlbumCount(album.id);
          return _ManagedAlbumRow(
            album: album,
            cover: cover,
            count: count,
            onTap: () => _openAlbum(album),
          );
        },
      ),
    );
  }

  Widget _buildUnorganized(
    BuildContext context,
    AppLocalizations l,
    List<DeviceAlbum> albums,
  ) {
    if (albums.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.text,
        backgroundColor: AppColors.sheet,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.55,
              child: EmptyState(
                icon: Icons.photo_library_rounded,
                title: l.tr('albumNoUnorganizedTitle'),
                message: l.tr('albumNoUnorganizedBody'),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.text,
      backgroundColor: AppColors.sheet,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        itemCount: albums.length,
        separatorBuilder: (_, __) => const Padding(
          padding: EdgeInsets.only(left: 84),
          child: SectionDivider(),
        ),
        itemBuilder: (context, index) {
          final album = albums[index];
          return _DeviceAlbumRow(
            key: ValueKey<String>('device_album_${album.relativePath}'),
            album: album,
            onTap: () {
              final openFolder = widget.onOpenFolder;
              if (openFolder != null) {
                openFolder(album.relativePath);
              } else {
                _importAlbum(preselectId: album.id);
              }
            },
            onImport: () => _importAlbum(preselectId: album.id),
          );
        },
      ),
    );
  }
}

class _AlbumsSegmentTabs extends StatelessWidget {
  const _AlbumsSegmentTabs({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
      child: Column(
        children: <Widget>[
          Row(
            children: List<Widget>.generate(labels.length, (index) {
              final active = index == selected;
              return Expanded(
                child: InkWell(
                  onTap: () => onChanged(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: <Widget>[
                        Text(
                          labels[index],
                          style: AppText.sectionLabel.copyWith(
                            color: active ? AppColors.text : AppColors.dim,
                            letterSpacing: 1.7,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 9),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: active ? 54 : 0,
                          height: 2,
                          decoration: BoxDecoration(
                            color: AppColors.text,
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
          const SectionDivider(),
        ],
      ),
    );
  }
}

class _ManagedAlbumRow extends StatelessWidget {
  const _ManagedAlbumRow({
    required this.album,
    required this.cover,
    required this.count,
    required this.onTap,
  });

  final ManagedAlbum album;
  final GalleryAsset? cover;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: <Widget>[
            _AlbumCover(cover: cover, linked: album.linkedToGallery),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (album.pinned) ...<Widget>[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.push_pin_rounded,
                      size: 14,
                      color: AppColors.muted,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              l.tr('photoCount', <String, Object?>{'count': count}),
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.dim,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceAlbumRow extends StatelessWidget {
  const _DeviceAlbumRow({
    super.key,
    required this.album,
    required this.onTap,
    required this.onImport,
  });

  final DeviceAlbum album;
  final VoidCallback onTap;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: <Widget>[
            _AlbumCover(cover: album.cover, linked: true),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              l.tr('photoCount', <String, Object?>{'count': album.count}),
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
            const SizedBox(width: 8),
            InkWell(
              key: ValueKey<String>('import_device_album_${album.id}'),
              onTap: onImport,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  l.tr('importButton'),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumCover extends StatelessWidget {
  const _AlbumCover({required this.cover, required this.linked});

  final GalleryAsset? cover;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 56,
        height: 56,
        child: cover != null
            ? MediaImage(
                asset: cover!,
                thumbnailSize: 180,
                fit: BoxFit.cover,
                background: AppColors.surface,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  linked
                      ? Icons.photo_album_rounded
                      : Icons.collections_bookmark_rounded,
                  color: AppColors.muted,
                  size: 24,
                ),
              ),
      ),
    );
  }
}

class _AddMenuRow extends StatelessWidget {
  const _AddMenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, size: 22, color: AppColors.text),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle, style: AppText.caption),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.dim,
            ),
          ],
        ),
      ),
    );
  }
}
