import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/l10n.dart';
import '../models.dart';
import 'app_scope.dart';

enum PillVariant { primary, secondary, danger, ghost }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillVariant.primary,
    this.icon,
    this.busy = false,
    this.expand = false,
    this.height = 50,
    this.padding = const EdgeInsets.symmetric(horizontal: 22),
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillVariant variant;
  final IconData? icon;
  final bool busy;
  final bool expand;
  final double height;
  final EdgeInsetsGeometry padding;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, border) = switch (variant) {
      PillVariant.primary => (
          AppColors.text,
          AppColors.black,
          null,
        ),
      PillVariant.secondary => (
          AppColors.surfaceHigh,
          AppColors.text,
          AppColors.border,
        ),
      PillVariant.danger => (
          AppColors.danger,
          Colors.white,
          null,
        ),
      PillVariant.ghost => (
          Colors.transparent,
          AppColors.text,
          null,
        ),
    };
    final disabled = onPressed == null || busy;
    return Semantics(
      button: true,
      enabled: !disabled,
      child: Opacity(
        opacity: onPressed == null && !busy ? 0.4 : 1,
        child: SizedBox(
          width: expand ? double.infinity : null,
          height: height,
          child: Material(
            color: background,
            clipBehavior: Clip.antiAlias,
            shape: StadiumBorder(
              side: border == null
                  ? BorderSide.none
                  : BorderSide(color: border),
            ),
            child: InkWell(
              autofocus: autofocus,
              onTap: disabled ? null : onPressed,
              splashColor: foreground.withOpacity(0.12),
              highlightColor: foreground.withOpacity(0.06),
              child: Padding(
                padding: padding,
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (busy)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation<Color>(foreground),
                        ),
                      )
                    else if (icon != null)
                      Icon(icon, size: 19, color: foreground),
                    if (busy || icon != null) const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.button.copyWith(color: foreground),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 42,
    this.iconSize = 22,
    this.backgroundColor,
    this.iconColor,
    this.badge,
    this.borderColor,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final String? badge;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor ?? AppColors.surface.withOpacity(0.88),
      shape: CircleBorder(
        side: BorderSide(color: borderColor ?? AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: onPressed == null ? AppColors.dim : (iconColor ?? AppColors.text),
          ),
        ),
      ),
    );
    final content = badge == null
        ? button
        : Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              button,
              Positioned(
                right: -5,
                top: -5,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 19),
                  height: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.black, width: 2),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          );
    if (tooltip == null) return content;
    return Tooltip(message: tooltip!, child: content);
  }
}

class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// A custom monochrome mark: three overlapping photo cards sliding apart.
class SweepBoxMark extends StatelessWidget {
  const SweepBoxMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tile = size * 0.58;
    Widget card(double opacity, double angle, {bool withDot = false}) {
      return Transform.rotate(
        angle: angle,
        child: Container(
          width: tile,
          height: tile * 0.82,
          decoration: BoxDecoration(
            color: AppColors.text.withOpacity(opacity),
            borderRadius: BorderRadius.circular(tile * 0.18),
          ),
          child: withDot
              ? Align(
                  alignment: Alignment.bottomRight,
                  child: Container(
                    width: tile * 0.24,
                    height: tile * 0.24,
                    margin: EdgeInsets.all(tile * 0.11),
                    decoration: const BoxDecoration(
                      color: AppColors.black,
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : null,
        ),
      );
    }

    return Semantics(
      label: 'SweepBox',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Transform.translate(
              offset: Offset(-size * 0.13, size * 0.05),
              child: card(0.35, -0.22),
            ),
            Transform.translate(
              offset: Offset(size * 0.11, -size * 0.07),
              child: card(0.62, 0.17),
            ),
            Transform.translate(
              offset: Offset(-size * 0.015, size * 0.06),
              child: card(1, -0.05, withDot: true),
            ),
          ],
        ),
      ),
    );
  }
}

class SheetGrabber extends StatelessWidget {
  const SheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        margin: const EdgeInsets.only(top: 10, bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.faint,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class SheetTitle extends StatelessWidget {
  const SheetTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.center = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final column = Column(
      crossAxisAlignment:
          center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: AppText.pageTitle.copyWith(fontSize: 23, height: 1.15),
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            subtitle!,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: AppText.bodyMuted,
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: column),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

Future<T?> showAppSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool isDismissible = true,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: AppColors.sheet,
    barrierColor: Colors.black.withOpacity(0.72),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
          child: SafeArea(
            top: false,
            child: builder(sheetContext),
          ),
        ),
      );
    },
  );
}

Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  Widget? extra,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.74),
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(title, style: AppText.pageTitle.copyWith(fontSize: 23)),
                  const SizedBox(height: 12),
                  Text(message, style: AppText.bodyMuted.copyWith(fontSize: 14.5)),
                  if (extra != null) ...<Widget>[
                    const SizedBox(height: 18),
                    extra,
                  ],
                  const SizedBox(height: 26),
                  Row(
                    children: <Widget>[
                      if (cancelLabel != null) ...<Widget>[
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(false),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: AppColors.muted,
                            ),
                            child: Text(cancelLabel),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: PillButton(
                          label: confirmLabel,
                          height: 46,
                          variant: destructive
                              ? PillVariant.danger
                              : PillVariant.primary,
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        action: actionLabel == null || onAction == null
            ? null
            : SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
}

void hapticLight() {
  HapticFeedback.lightImpact();
}

class MediaImage extends StatelessWidget {
  const MediaImage({
    super.key,
    required this.asset,
    this.original = false,
    this.thumbnailSize = 480,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.background,
    this.errorIconSize = 26,
  });

  final GalleryAsset asset;
  final bool original;
  final int thumbnailSize;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Color? background;
  final double errorIconSize;

  @override
  Widget build(BuildContext context) {
    final controller = context.app;
    final provider = controller.imageProvider(
      asset,
      original: original,
      thumbnailSize: thumbnailSize,
    );
    return ColoredBox(
      color: background ?? AppColors.surface,
      child: Image(
        image: provider,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        filterQuality: original ? FilterQuality.medium : FilterQuality.low,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Center(
            child: Icon(
              Icons.broken_image_rounded,
              color: AppColors.dim,
              size: errorIconSize,
            ),
          );
        },
      ),
    );
  }
}

class VideoBadge extends StatelessWidget {
  const VideoBadge({super.key, required this.duration, this.compact = false});

  final Duration duration;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.62),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.play_arrow_rounded,
            size: compact ? 12 : 14,
            color: Colors.white,
          ),
          const SizedBox(width: 1),
          Text(
            formatDuration(duration),
            style: TextStyle(
              fontSize: compact ? 9.5 : 11,
              height: 1,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.asset,
    this.onTap,
    this.onLongPress,
    this.thumbnailSize = 360,
    this.borderRadius = BorderRadius.zero,
    this.showFavoriteBadge = true,
    this.heroTag,
  });

  final GalleryAsset asset;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final int thumbnailSize;
  final BorderRadius borderRadius;
  final bool showFavoriteBadge;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final controller = context.app;
    Widget image = MediaImage(
      asset: asset,
      thumbnailSize: thumbnailSize,
      fit: BoxFit.cover,
      background: AppColors.surface,
      errorIconSize: 22,
    );
    if (heroTag != null) {
      image = Hero(tag: heroTag!, child: image);
    }
    final isFavorite = controller.isFavorite(asset);
    return ClipRRect(
      borderRadius: borderRadius,
      child: Material(
        color: AppColors.surface,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              image,
              if (asset.isVideo)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: VideoBadge(duration: asset.duration, compact: true),
                ),
              if (showFavoriteBadge && isFavorite)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.58),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite_rounded,
                      size: 12,
                      color: Colors.white,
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

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.padding = const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, size: 36, color: AppColors.muted),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.pageTitle.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.bodyMuted,
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 26),
              PillButton(
                label: actionLabel!,
                onPressed: onAction,
                height: 46,
              ),
            ],
            if (secondaryActionLabel != null && onSecondaryAction != null) ...<Widget>[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onSecondaryAction,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.muted,
                ),
                child: Text(secondaryActionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SectionDivider extends StatelessWidget {
  const SectionDivider({super.key, this.height = 1, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: color ?? AppColors.border,
    );
  }
}

class SheetCloseButton extends StatelessWidget {
  const SheetCloseButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return CircleIconButton(
      icon: Icons.close_rounded,
      size: 34,
      iconSize: 19,
      backgroundColor: AppColors.surface,
      borderColor: AppColors.border,
      tooltip: context.l.tr('close'),
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}
