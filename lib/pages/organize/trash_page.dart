import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../utils/links.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';

class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  bool _busy = false;

  Future<void> _deleteAll() async {
    final l = context.l;
    final controller = context.app;
    final ids = controller.pendingDeleteAssets
        .map((asset) => asset.id)
        .toList(growable: false);
    if (ids.isEmpty) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: ids.length == 1
          ? l.tr('trashDeleteConfirmSingleTitle')
          : l.tr(
              'trashDeleteConfirmTitle',
              <String, Object?>{'count': ids.length},
            ),
      message: ids.length == 1
          ? l.tr('trashDeleteConfirmSingleBody')
          : l.tr(
              'trashDeleteConfirmBody',
              <String, Object?>{'count': ids.length},
            ),
      confirmLabel: l.tr('destructiveDelete'),
      cancelLabel: l.tr('cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final deleted = await controller.deleteAssetsNow(ids);
    if (!mounted) return;
    setState(() => _busy = false);
    if (deleted.isEmpty) {
      showAppSnackBar(context, l.tr('trashDeleteFailed'));
      return;
    }
    await _showDeletedDialog(deleted.length);
  }

  Future<void> _deleteOne(GalleryAsset asset) async {
    final l = context.l;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.tr('trashDeleteConfirmSingleTitle'),
      message: l.tr('trashDeleteConfirmSingleBody'),
      confirmLabel: l.tr('destructiveDelete'),
      cancelLabel: l.tr('cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final deleted = await context.app.deleteAssetsNow(<String>[asset.id]);
    if (!mounted) return;
    setState(() => _busy = false);
    if (deleted.isEmpty) {
      showAppSnackBar(context, l.tr('trashDeleteFailed'));
      return;
    }
    await _showDeletedDialog(1);
  }

  Future<void> _showDeletedDialog(int count) async {
    final l = context.l;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.74),
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 52,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    count == 1
                        ? l.tr('trashDeletedSingleTitle')
                        : l.tr('trashDeletedTitle'),
                    textAlign: TextAlign.center,
                    style: AppText.pageTitle.copyWith(fontSize: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.tr('trashDeletedBody'),
                    textAlign: TextAlign.center,
                    style: AppText.bodyMuted,
                  ),
                  const SizedBox(height: 20),
                  TextButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      shareAppText(context);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.muted,
                    ),
                    child: Text(l.tr('shareButton')),
                  ),
                  const SizedBox(height: 4),
                  PillButton(
                    label: l.tr('dismiss'),
                    expand: true,
                    height: 48,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _recoverAll() async {
    final l = context.l;
    final count = context.app.pendingDeleteCount;
    if (count == 0) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: count == 1
          ? l.tr('trashRecoverSingleTitle')
          : l.tr(
              'trashRecoverTitle',
              <String, Object?>{'count': count},
            ),
      message: count == 1
          ? l.tr('trashRecoverSingleBody')
          : l.tr('trashRecoverBody'),
      confirmLabel: l.tr('recoverButton'),
      cancelLabel: l.tr('cancel'),
    );
    if (!confirmed || !mounted) return;
    await context.app.recoverAllTrash();
    if (mounted) {
      showAppSnackBar(context, l.tr('trashRecoveredAll'));
    }
  }

  Future<void> _showAssetActions(GalleryAsset asset) async {
    final l = context.l;
    await showAppSheet<void>(
      context,
      (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SheetGrabber(),
            SheetTitle(
              title: asset.displayTitle,
              subtitle: l.tr('photoActions'),
              trailing: const SheetCloseButton(),
            ),
            InkWell(
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.app.recoverTrashAsset(asset.id);
                showAppSnackBar(context, l.tr('trashRecoveredOne'));
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.restore_rounded),
                    const SizedBox(width: 14),
                    Text(l.tr('recoverPhotoAction'), style: AppText.body),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () {
                Navigator.of(sheetContext).pop();
                _deleteOne(asset);
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.dangerText,
                    ),
                    const SizedBox(width: 14),
                    Text(
                      l.tr('deletePhotoNowAction'),
                      style: AppText.body.copyWith(
                        color: AppColors.dangerText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final assets = controller.pendingDeleteAssets;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.keyboard_arrow_down_rounded,
                    tooltip: l.tr('close'),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Text(
                          l.tr('titleTrash'),
                          style: AppText.headerSmall.copyWith(
                            letterSpacing: 3.4,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          l.tr('trashSubtitle'),
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 42),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: assets.isEmpty
                  ? EmptyState(
                      icon: Icons.delete_sweep_rounded,
                      title: l.tr('trashEmptyTitle'),
                      message: l.tr('trashEmptyBody'),
                      actionLabel: l.tr('dismiss'),
                      onAction: () => Navigator.of(context).maybePop(),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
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
                          thumbnailSize: 300,
                          borderRadius: BorderRadius.circular(4),
                          onTap: _busy
                              ? null
                              : () => _showAssetActions(asset),
                        );
                      },
                    ),
            ),
            if (assets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Column(
                  children: <Widget>[
                    PillButton(
                      label: l.tr('deleteAllPhotos'),
                      icon: Icons.delete_outline_rounded,
                      variant: PillVariant.danger,
                      expand: true,
                      height: 48,
                      busy: _busy,
                      onPressed: _busy ? null : _deleteAll,
                    ),
                    const SizedBox(height: 10),
                    PillButton(
                      label: l.tr('recoverAllPhotos'),
                      icon: Icons.restore_rounded,
                      variant: PillVariant.secondary,
                      expand: true,
                      height: 48,
                      onPressed: _busy ? null : _recoverAll,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
