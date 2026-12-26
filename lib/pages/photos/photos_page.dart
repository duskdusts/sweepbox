import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../viewer/photo_viewer_page.dart';

class PhotosPage extends StatefulWidget {
  const PhotosPage({super.key});

  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
  int _segment = 0;

  Future<void> _refresh() => context.app.refreshPermissionAndLibrary();

  Future<void> _openViewer(List<GalleryAsset> assets, int index) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerPage(assets: assets, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final timeline = controller.timelineAssets();
    final favorites = controller.favoriteAssets;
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
                  const SizedBox(width: 42),
                  Expanded(
                    child: Text(
                      l.tr('titlePhotos'),
                      textAlign: TextAlign.center,
                      style: AppText.headerSmall.copyWith(
                        fontSize: 17.5,
                        letterSpacing: l.isChinese ? 1.2 : 3.4,
                      ),
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: l.tr('refreshLibrary'),
                    onPressed: controller.loadingLibrary ? null : _refresh,
                  ),
                ],
              ),
            ),
            _SegmentTabs(
              labels: <String>[
                l.tr('timeline').toUpperCase(),
                l.tr('favorites').toUpperCase(),
              ],
              selected: _segment,
              onChanged: (value) => setState(() => _segment = value),
            ),
            Expanded(
              child: _segment == 0
                  ? _buildTimeline(context, l, timeline)
                  : _buildFavorites(context, l, favorites),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline(
    BuildContext context,
    AppLocalizations l,
    List<GalleryAsset> timeline,
  ) {
    if (timeline.isEmpty) {
      final controller = context.app;
      return RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.text,
        backgroundColor: AppColors.sheet,
        child: controller.lastError != null
            ? EmptyState(
                icon: Icons.error_outline_rounded,
                title: l.tr('libraryLoadError'),
                message: controller.lastError!,
                actionLabel: l.tr('retry'),
                onAction: controller.refreshPermissionAndLibrary,
                secondaryActionLabel: l.tr('openSettings'),
                onSecondaryAction: controller.openSystemSettings,
              )
            : controller.limitedAccess
                ? EmptyState(
                    icon: Icons.photo_library_outlined,
                    title: l.tr('accessLimitedTitle'),
                    message: l.tr('accessLimitedBody'),
                    actionLabel: l.tr('onboardManageAccess'),
                    onAction: controller.manageLimitedAccess,
                    secondaryActionLabel: l.tr('openSettings'),
                    onSecondaryAction: controller.openSystemSettings,
                  )
                : EmptyState(
                    icon: Icons.photo_library_rounded,
                    title: l.tr('photosNoPhotosTitle'),
                    message: l.tr('photosNoPhotosBody'),
                  ),
      );
    }
    final groups = <DateTime, List<GalleryAsset>>{};
    for (final asset in timeline) {
      final key = DateTime(asset.createdAt.year, asset.createdAt.month);
      groups.putIfAbsent(key, () => <GalleryAsset>[]).add(asset);
    }
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    final slivers = <Widget>[];
    for (final month in keys) {
      final members = groups[month]!;
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
            child: Row(
              children: <Widget>[
                Text(
                  formatMonthYear(month, zh: l.isChinese),
                  style: AppText.pageTitle.copyWith(fontSize: 19),
                ),
                const Spacer(),
                Text(
                  l.tr(
                    'itemCount',
                    <String, Object?>{'count': members.length},
                  ),
                  style: AppText.caption,
                ),
              ],
            ),
          ),
        ),
      );
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final asset = members[index];
                final globalIndex = timeline.indexWhere(
                  (item) => item.id == asset.id,
                );
                return PhotoTile(
                  asset: asset,
                  thumbnailSize: 320,
                  borderRadius: BorderRadius.circular(3),
                  onTap: () => _openViewer(
                    timeline,
                    globalIndex < 0 ? index : globalIndex,
                  ),
                );
              },
              childCount: members.length,
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.text,
      backgroundColor: AppColors.sheet,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          ...slivers,
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _buildFavorites(
    BuildContext context,
    AppLocalizations l,
    List<GalleryAsset> favorites,
  ) {
    if (favorites.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.text,
        backgroundColor: AppColors.sheet,
        child: EmptyState(
          icon: Icons.favorite_border_rounded,
          title: l.tr('photosNoFavoritesTitle'),
          message: l.tr('photosNoFavoritesBody'),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.text,
      backgroundColor: AppColors.sheet,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(3, 12, 3, 0),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  return PhotoTile(
                    asset: favorites[index],
                    thumbnailSize: 320,
                    borderRadius: BorderRadius.circular(3),
                    onTap: () => _openViewer(favorites, index),
                  );
                },
                childCount: favorites.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _SegmentTabs extends StatelessWidget {
  const _SegmentTabs({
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
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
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
                            letterSpacing: 1.8,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 2,
                          width: active ? 44 : 0,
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
          const SectionDivider(color: AppColors.border),
        ],
      ),
    );
  }
}
