import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../albums/album_dialogs.dart';
import '../organize/organize_sheets.dart';

class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.assets,
    this.initialIndex = 0,
    this.currentAlbumId,
  });

  final List<GalleryAsset> assets;
  final int initialIndex;
  final String? currentAlbumId;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final List<GalleryAsset> _assets = List<GalleryAsset>.from(
    widget.assets,
  );
  late int _index = widget.initialIndex.clamp(
    0,
    widget.assets.isEmpty ? 0 : widget.assets.length - 1,
  );
  late final PageController _pageController = PageController(
    initialPage: _index,
  );
  bool _acting = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  GalleryAsset get _current => _assets[_index];

  Future<void> _toggleFavorite() async {
    final controller = context.app;
    final wasFavorite = controller.isFavorite(_current);
    await controller.toggleFavorite(_current);
    if (!mounted) return;
    showAppSnackBar(
      context,
      context.l.tr(
        wasFavorite ? 'removedFromFavorites' : 'addedToFavorites',
      ),
    );
  }

  Future<void> _move() async {
    if (_acting) return;
    final controller = context.app;
    final asset = _current;
    final album = await pickOrCreateTargetAlbum(
      context,
      currentAlbumId: widget.currentAlbumId ?? controller.albumIdOfAsset(asset),
    );
    if (!mounted || album == null) return;
    setState(() => _acting = true);
    final ok = await controller.moveAssetImmediately(asset, album.id);
    if (!mounted) return;
    setState(() => _acting = false);
    if (!ok) return;
    showAppSnackBar(
      context,
      context.l.tr('movedToAlbum', <String, Object?>{'name': album.name}),
    );
  }

  Future<void> _delete() async {
    if (_acting) return;
    final l = context.l;
    final asset = _current;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.tr('viewerDeleteTitle'),
      message: l.tr('viewerDeleteDescription'),
      confirmLabel: l.tr('viewerRemoveButton'),
      cancelLabel: l.tr('cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _acting = true);
    final deleted = await context.app.deleteAssetsNow(<String>[asset.id]);
    if (!mounted) return;
    setState(() => _acting = false);
    if (deleted.isEmpty) {
      showAppSnackBar(context, l.tr('viewerDeleteFailed'));
      return;
    }
    final remaining = List<GalleryAsset>.from(_assets);
    final removedIndex = remaining.indexWhere((item) => item.id == asset.id);
    if (removedIndex >= 0) remaining.removeAt(removedIndex);
    if (remaining.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    final nextIndex = _index.clamp(0, remaining.length - 1);
    setState(() {
      _assets
        ..clear()
        ..addAll(remaining);
      _index = nextIndex;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.jumpToPage(nextIndex);
    });
  }

  Future<void> _share() => sharePhotoAsset(context, _current);

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    if (_assets.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.black,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: CircleIconButton(
                icon: Icons.close_rounded,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
      );
    }
    final asset = _current;
    final isFavorite = controller.isFavorite(asset);
    final media = MediaQuery.of(context);
    final details = <String>[
      formatShortDate(asset.createdAt, zh: l.isChinese),
      if (formatDimensions(asset.width, asset.height).isNotEmpty)
        formatDimensions(asset.width, asset.height),
      if (asset.isVideo) formatDuration(asset.duration),
    ];

    return Scaffold(
      backgroundColor: AppColors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          PageView.builder(
            controller: _pageController,
            itemCount: _assets.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              final item = _assets[index];
              return _MediaViewer(
                key: ValueKey<String>(item.id),
                asset: item,
              );
            },
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  12,
                  media.padding.top + 8,
                  12,
                  26,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.black.withOpacity(0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    CircleIconButton(
                      icon: Icons.close_rounded,
                      tooltip: l.tr('close'),
                      backgroundColor: Colors.black.withOpacity(0.35),
                      borderColor: Colors.white.withOpacity(0.12),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        l.tr(
                          'viewerPhoto',
                          <String, Object?>{
                            'index': '${_index + 1}',
                            'total': '${_assets.length}',
                          },
                        ),
                        textAlign: TextAlign.center,
                        style: AppText.captionStrong.copyWith(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 42),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                70,
                20,
                media.padding.bottom + 14,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.transparent,
                    Colors.black.withOpacity(0.86),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    asset.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      _ViewerActionButton(
                        icon: isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: isFavorite
                            ? l.tr('unfavorite')
                            : l.tr('favorite'),
                        color: isFavorite ? AppColors.favorite : AppColors.text,
                        onTap: _toggleFavorite,
                      ),
                      _ViewerActionButton(
                        icon: Icons.drive_file_move_outline,
                        label: l.tr('move'),
                        onTap: _move,
                      ),
                      _ViewerActionButton(
                        icon: Icons.ios_share_rounded,
                        label: l.tr('share'),
                        onTap: _share,
                      ),
                      _ViewerActionButton(
                        icon: Icons.delete_outline_rounded,
                        label: l.tr('delete'),
                        color: AppColors.dangerText,
                        onTap: _delete,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerActionButton extends StatelessWidget {
  const _ViewerActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.42),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: Icon(icon, size: 22, color: color ?? AppColors.text),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaViewer extends StatelessWidget {
  const _MediaViewer({super.key, required this.asset});

  final GalleryAsset asset;

  @override
  Widget build(BuildContext context) {
    if (asset.isVideo) {
      return _VideoPlayerView(asset: asset);
    }
    return Center(
      child: InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        clipBehavior: Clip.none,
        child: SizedBox.expand(
          child: MediaImage(
            asset: asset,
            original: true,
            fit: BoxFit.contain,
            background: AppColors.black,
          ),
        ),
      ),
    );
  }
}

class _VideoPlayerView extends StatefulWidget {
  const _VideoPlayerView({required this.asset});

  final GalleryAsset asset;

  @override
  State<_VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<_VideoPlayerView> {
  VideoPlayerController? _controller;
  bool _started = false;
  bool _loading = true;
  bool _error = false;
  bool _showControls = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      unawaited(_initialize());
    }
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    final path = await context.app.filePathForShare(widget.asset);
    if (!mounted) return;
    if (path == null) {
      setState(() {
        _loading = false;
        _error = true;
      });
      return;
    }
    final previous = _controller;
    _controller = null;
    await previous?.dispose();
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await controller.setLooping(false);
      await controller.play();
      setState(() {
        _loading = false;
        _error = false;
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
    setState(() => _showControls = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(height: 14),
            Text(l.tr('viewerVideoLoading'), style: AppText.bodyMuted),
          ],
        ),
      );
    }
    if (_error || _controller == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.videocam_off_rounded,
              size: 42,
              color: AppColors.muted,
            ),
            const SizedBox(height: 14),
            Text(l.tr('viewerVideoError'), style: AppText.bodyMuted),
            const SizedBox(height: 16),
            PillButton(
              label: l.tr('viewerRetry'),
              height: 42,
              onPressed: _initialize,
            ),
          ],
        ),
      );
    }
    final controller = _controller!;
    return Center(
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final duration = value.duration;
          final position = value.position;
          return AspectRatio(
            aspectRatio: value.aspectRatio == 0 ? 16 / 9 : value.aspectRatio,
            child: GestureDetector(
              onTap: _togglePlay,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  VideoPlayer(controller),
                  if (!value.isPlaying)
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  if (_showControls)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 22, 10, 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Colors.transparent,
                              Colors.black.withOpacity(0.78),
                            ],
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            IconButton(
                              onPressed: _togglePlay,
                              color: Colors.white,
                              icon: Icon(
                                value.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              tooltip: value.isPlaying
                                  ? l.tr('viewerPause')
                                  : l.tr('viewerPlay'),
                            ),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 5,
                                  ),
                                  overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 12,
                                  ),
                                  activeTrackColor: AppColors.text,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: AppColors.text,
                                ),
                                child: Slider(
                                  min: 0,
                                  max: duration.inMilliseconds <= 0
                                      ? 1
                                      : duration.inMilliseconds.toDouble(),
                                  value: position.inMilliseconds
                                      .clamp(
                                        0,
                                        duration.inMilliseconds <= 0
                                            ? 1
                                            : duration.inMilliseconds,
                                      )
                                      .toDouble(),
                                  onChanged: (milliseconds) {
                                    controller.seekTo(
                                      Duration(
                                        milliseconds: milliseconds.round(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            Text(
                              '${formatDuration(position)} / ${formatDuration(duration)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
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
