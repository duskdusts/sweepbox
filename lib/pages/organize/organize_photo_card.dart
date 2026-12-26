import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/common.dart';

enum PhotoSwipeDirection { up, down, left, right }

class OrganizePhotoCard extends StatefulWidget {
  const OrganizePhotoCard({
    super.key,
    required this.asset,
    required this.canBrowse,
    required this.onTrash,
    required this.onFavorite,
    required this.onNext,
    required this.onPrevious,
    required this.onLongPress,
    required this.onOpenFullscreen,
    this.showHint = true,
  });

  final GalleryAsset asset;
  final bool canBrowse;
  final Future<void> Function() onTrash;
  final Future<void> Function() onFavorite;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;
  final VoidCallback onLongPress;
  final VoidCallback onOpenFullscreen;
  final bool showHint;

  @override
  State<OrganizePhotoCard> createState() => _OrganizePhotoCardState();
}

class _OrganizePhotoCardState extends State<OrganizePhotoCard>
    with SingleTickerProviderStateMixin {
  Offset _offset = Offset.zero;
  bool _animating = false;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 210),
  );
  Offset _animationStart = Offset.zero;
  Offset _animationEnd = Offset.zero;
  VoidCallback? _animationDone;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final t = Curves.easeOutCubic.transform(_controller.value);
      if (!mounted) return;
      setState(() {
        _offset = Offset.lerp(_animationStart, _animationEnd, t) ?? Offset.zero;
      });
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        final done = _animationDone;
        _animationDone = null;
        done?.call();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(Offset target, {VoidCallback? onDone}) {
    _animationStart = _offset;
    _animationEnd = target;
    _animationDone = onDone;
    _controller
      ..duration = const Duration(milliseconds: 210)
      ..forward(from: 0);
  }

  Future<void> _commit(PhotoSwipeDirection direction) async {
    final media = MediaQuery.of(context);
    final target = switch (direction) {
      PhotoSwipeDirection.up => Offset(0, -media.size.height * 1.25),
      PhotoSwipeDirection.down => Offset(0, media.size.height * 1.25),
      PhotoSwipeDirection.left => Offset(-media.size.width * 1.2, 0),
      PhotoSwipeDirection.right => Offset(media.size.width * 1.2, 0),
    };
    hapticLight();
    _animating = true;
    _animateTo(target, onDone: () {
      unawaited(_runAction(direction));
    });
  }

  Future<void> _runAction(PhotoSwipeDirection direction) async {
    try {
      switch (direction) {
        case PhotoSwipeDirection.up:
          await widget.onTrash();
        case PhotoSwipeDirection.down:
          await widget.onFavorite();
        case PhotoSwipeDirection.left:
          await widget.onNext();
        case PhotoSwipeDirection.right:
          await widget.onPrevious();
      }
    } finally {
      if (mounted) {
        _controller.stop();
        setState(() {
          _offset = Offset.zero;
          _animating = false;
        });
      }
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_animating) return;
    setState(() {
      _offset += details.delta;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_animating) return;
    final velocity = details.velocity.pixelsPerSecond;
    const threshold = 64.0;
    final fling = velocity.distance > 650;
    PhotoSwipeDirection? direction;
    if (_offset.dy.abs() >= _offset.dx.abs()) {
      if (_offset.dy < -threshold || (fling && velocity.dy < -650)) {
        direction = PhotoSwipeDirection.up;
      } else if (_offset.dy > threshold || (fling && velocity.dy > 650)) {
        direction = PhotoSwipeDirection.down;
      }
    } else {
      if (_offset.dx < -threshold || (fling && velocity.dx < -650)) {
        direction = PhotoSwipeDirection.left;
      } else if (_offset.dx > threshold || (fling && velocity.dx > 650)) {
        direction = PhotoSwipeDirection.right;
      }
    }
    if (direction == null) {
      _animating = true;
      _animateTo(Offset.zero, onDone: () {
        if (mounted) {
          setState(() => _animating = false);
        }
      });
      return;
    }
    if ((direction == PhotoSwipeDirection.left ||
            direction == PhotoSwipeDirection.right) &&
        !widget.canBrowse) {
      _animating = true;
      _animateTo(Offset.zero, onDone: () {
        if (mounted) setState(() => _animating = false);
      });
      return;
    }
    unawaited(_commit(direction));
  }

  PhotoSwipeDirection? _activeDirection() {
    if (_offset.distance < 14) return null;
    if (_offset.dy.abs() >= _offset.dx.abs()) {
      return _offset.dy < 0
          ? PhotoSwipeDirection.up
          : PhotoSwipeDirection.down;
    }
    return _offset.dx < 0
        ? PhotoSwipeDirection.left
        : PhotoSwipeDirection.right;
  }

  double _progressFor(PhotoSwipeDirection direction) {
    final value = switch (direction) {
      PhotoSwipeDirection.up => -_offset.dy,
      PhotoSwipeDirection.down => _offset.dy,
      PhotoSwipeDirection.left => -_offset.dx,
      PhotoSwipeDirection.right => _offset.dx,
    };
    return (value / 110).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final width = MediaQuery.sizeOf(context).width;
    final angle = (_offset.dx / width) * 0.11;
    final active = _activeDirection();
    final progress = active == null ? 0.0 : _progressFor(active);
    final label = switch (active) {
      PhotoSwipeDirection.up => l.tr('actionTrash'),
      PhotoSwipeDirection.down => l.tr('favorite'),
      PhotoSwipeDirection.left => l.tr('next'),
      PhotoSwipeDirection.right => l.tr('previous'),
      null => '',
    };
    final icon = switch (active) {
      PhotoSwipeDirection.up => Icons.delete_outline_rounded,
      PhotoSwipeDirection.down => Icons.favorite_border_rounded,
      PhotoSwipeDirection.left => Icons.chevron_left_rounded,
      PhotoSwipeDirection.right => Icons.chevron_right_rounded,
      null => Icons.swipe_rounded,
    };
    final tint = switch (active) {
      PhotoSwipeDirection.up => AppColors.danger,
      PhotoSwipeDirection.down => AppColors.favorite,
      _ => Colors.white,
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      onLongPress: _animating ? null : widget.onLongPress,
      child: Transform.translate(
        offset: _offset,
        child: Transform.rotate(
          angle: angle,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  color: AppColors.black,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withOpacity(0.6),
                      blurRadius: 28,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    MediaImage(
                      asset: widget.asset,
                      original: true,
                      fit: BoxFit.contain,
                      background: AppColors.black,
                    ),
                    // Bottom scrim keeps the hint legible on bright photos.
                    if (widget.showHint)
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.center,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.transparent,
                                Colors.black.withOpacity(0.72),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (widget.asset.isVideo)
                      Center(
                        child: GestureDetector(
                          onTap: widget.onOpenFullscreen,
                          child: Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.55),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.28),
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 38,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: CircleIconButton(
                        icon: Icons.open_in_full_rounded,
                        size: 38,
                        iconSize: 17,
                        backgroundColor: Colors.black.withOpacity(0.48),
                        borderColor: Colors.white.withOpacity(0.14),
                        tooltip: l.tr('actionViewFullscreen'),
                        onPressed: widget.onOpenFullscreen,
                      ),
                    ),
                    if (widget.showHint)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Text(
                          l.tr('organizeHint'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: Color(0xCCFFFFFF),
                            shadows: <Shadow>[
                              Shadow(
                                color: Colors.black,
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (active != null && progress > 0.06)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        color: tint.withOpacity(
                          active == PhotoSwipeDirection.up ||
                                  active == PhotoSwipeDirection.down
                              ? progress * 0.18
                              : 0,
                        ),
                        border: Border.all(
                          color: tint.withOpacity(progress * 0.75),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              if (active != null && progress > 0.12)
                Positioned(
                  top: 22,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Opacity(
                        opacity: progress.clamp(0.0, 1.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.72),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: tint.withOpacity(0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(icon, size: 18, color: tint),
                              const SizedBox(width: 6),
                              Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
