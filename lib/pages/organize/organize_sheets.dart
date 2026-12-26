import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';

Future<void> sharePhotoAsset(BuildContext context, GalleryAsset asset) async {
  final controller = context.app;
  final path = await controller.filePathForShare(asset);
  if (!context.mounted) return;
  if (path == null) {
    showAppSnackBar(context, context.l.tr('viewerFileUnavailable'));
    return;
  }
  try {
    await Share.shareXFiles(<XFile>[XFile(path)]);
  } catch (_) {
    if (!context.mounted) return;
    showAppSnackBar(context, context.l.tr('viewerShareFailed'));
  }
}

Future<void> showOrganizePhotoActionsSheet(
  BuildContext context, {
  required GalleryAsset asset,
  required bool favorite,
  VoidCallback? onView,
  Future<void> Function()? onMove,
  Future<void> Function()? onFavorite,
  Future<void> Function()? onTrash,
  Future<void> Function()? onShare,
}) {
  return showAppSheet<void>(
    context,
    (sheetContext) {
      final l = sheetContext.l;
      Widget row({
        required IconData icon,
        required String label,
        required VoidCallback? onTap,
        Color? color,
      }) {
        return InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: color ?? AppColors.text,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: AppText.body.copyWith(color: color ?? AppColors.text),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      void closeThen(Future<void> Function()? action) {
        Navigator.of(sheetContext).pop();
        if (action != null) unawaited(action());
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SheetGrabber(),
          SheetTitle(
            title: l.tr('photoActions'),
            subtitle: asset.displayTitle,
            trailing: const SheetCloseButton(),
          ),
          if (onView != null)
            row(
              icon: Icons.open_in_full_rounded,
              label: l.tr('actionViewFullscreen'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onView();
              },
            ),
          if (onMove != null)
            row(
              icon: Icons.drive_file_move_outline,
              label: l.tr('actionMoveToAlbum'),
              onTap: () => closeThen(onMove),
            ),
          if (onFavorite != null)
            row(
              icon: favorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              label: favorite ? l.tr('actionUnfavorite') : l.tr('actionFavorite'),
              color: favorite ? AppColors.favorite : null,
              onTap: () => closeThen(onFavorite),
            ),
          if (onShare != null)
            row(
              icon: Icons.ios_share_rounded,
              label: l.tr('actionShare'),
              onTap: () => closeThen(onShare),
            ),
          if (onTrash != null)
            row(
              icon: Icons.delete_outline_rounded,
              label: l.tr('actionTrash'),
              color: AppColors.dangerText,
              onTap: () => closeThen(onTrash),
            ),
          const SizedBox(height: 20),
        ],
      );
    },
  );
}

Future<void> showInstructionsSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    (sheetContext) {
      final l = sheetContext.l;
      Widget line(IconData icon, String text) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(icon, size: 22, color: AppColors.text),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(text, style: AppText.body),
              ),
            ],
          ),
        );
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SheetGrabber(),
          SheetTitle(
            title: l.tr('instructionsTitle'),
            trailing: const SheetCloseButton(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              children: <Widget>[
                line(Icons.swipe_left_rounded, l.tr('instructionsSwipeNext')),
                line(
                  Icons.swipe_up_rounded,
                  l.tr('instructionsSwipeTrash'),
                ),
                line(Icons.touch_app_rounded, l.tr('instructionsTapSort')),
                line(Icons.undo_rounded, l.tr('instructionsUndo')),
                line(
                  Icons.favorite_border_rounded,
                  l.tr('instructionsSwipeFavorite'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
            child: Text(
              l.tr('instructionsApplyWarning'),
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: AppColors.muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
            child: PillButton(
              label: l.tr('instructionsOkay'),
              expand: true,
              height: 48,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ),
        ],
      );
    },
  );
}

Future<void> showTaskPickerSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    (sheetContext) => const _TaskPickerSheet(),
  );
}

class _TaskPickerSheet extends StatelessWidget {
  const _TaskPickerSheet();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final base = controller.unsortedAssets;
    final now = DateTime.now();
    int countWhere(bool Function(GalleryAsset) test) =>
        base.where(test).length;

    final months = <DateTime, int>{};
    for (final asset in base) {
      final month = DateTime(asset.createdAt.year, asset.createdAt.month);
      months[month] = (months[month] ?? 0) + 1;
    }
    final monthList = months.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final folderCount = <String, int>{};
    for (final album in controller.unmanagedDeviceAlbums) {
      final count = base
          .where((asset) => asset.albumPath == album.relativePath)
          .length;
      if (count > 0) folderCount[album.relativePath] = count;
    }
    final folders = <DeviceAlbum>[];
    final seenFolders = <String>{};
    for (final album in controller.unmanagedDeviceAlbums) {
      if (folderCount[album.relativePath] == null) continue;
      if (!seenFolders.add(album.relativePath)) continue;
      folders.add(album);
    }
    folders.sort(
      (a, b) => (folderCount[b.relativePath] ?? 0)
          .compareTo(folderCount[a.relativePath] ?? 0),
    );

    bool selected(OrganizeTask task, {DateTime? month, String? folder}) {
      if (controller.currentTask != task) return false;
      if (task == OrganizeTask.month) {
        final current = controller.taskMonth;
        return current != null &&
            current.year == month?.year &&
            current.month == month?.month;
      }
      if (task == OrganizeTask.folder) {
        return controller.taskFolderPath == normalizeRelativePath(folder);
      }
      return true;
    }

    Widget sectionLabel(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Text(text, style: AppText.sectionLabel),
        );

    Widget row({
      required IconData icon,
      required String label,
      required int? count,
      required bool isSelected,
      required VoidCallback onTap,
      String? trailingLabel,
    }) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.text
                      : AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: isSelected ? Colors.black : AppColors.text,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: AppText.body.copyWith(
                    fontWeight:
                        isSelected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              if (count != null)
                Text(
                  formatCount(count),
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              if (trailingLabel != null)
                Text(
                  trailingLabel,
                  style: AppText.caption.copyWith(color: AppColors.muted),
                ),
              if (isSelected)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: AppColors.text,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    void choose(OrganizeTask task) {
      Navigator.of(context).pop();
      context.app.setTask(task);
    }

    return FractionallySizedBox(
      heightFactor: 0.86,
      child: Column(
        children: <Widget>[
          const SheetGrabber(),
          SheetTitle(
            title: l.tr('taskTitle'),
            trailing: const SheetCloseButton(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 20),
              children: <Widget>[
                row(
                  icon: Icons.inbox_rounded,
                  label: l.tr('taskAllUnsorted'),
                  count: base.length,
                  isSelected: selected(OrganizeTask.unsorted),
                  onTap: () => choose(OrganizeTask.unsorted),
                ),
                row(
                  icon: Icons.schedule_rounded,
                  label: l.tr('taskRecent'),
                  count: countWhere(
                    (asset) => !asset.createdAt.isBefore(
                      now.subtract(const Duration(days: 30)),
                    ),
                  ),
                  isSelected: selected(OrganizeTask.recent),
                  onTap: () => choose(OrganizeTask.recent),
                ),
                row(
                  icon: Icons.history_rounded,
                  label: l.tr('taskOnThisDay'),
                  count: countWhere(
                    (asset) =>
                        asset.createdAt.month == now.month &&
                        asset.createdAt.day == now.day,
                  ),
                  isSelected: selected(OrganizeTask.onThisDay),
                  onTap: () => choose(OrganizeTask.onThisDay),
                ),
                sectionLabel(l.tr('taskScreenshots').toUpperCase()),
                row(
                  icon: Icons.screenshot_rounded,
                  label: l.tr('taskScreenshots'),
                  count: countWhere((asset) => asset.isScreenshot),
                  isSelected: selected(OrganizeTask.screenshots),
                  onTap: () => choose(OrganizeTask.screenshots),
                ),
                row(
                  icon: Icons.copy_all_rounded,
                  label: l.tr('taskDuplicates'),
                  count: null,
                  isSelected: selected(OrganizeTask.duplicates),
                  onTap: () => choose(OrganizeTask.duplicates),
                  trailingLabel: controller.scanningDuplicates
                      ? l.tr('organizeScanTitle')
                      : null,
                ),
                row(
                  icon: Icons.videocam_rounded,
                  label: l.tr('taskVideos'),
                  count: countWhere((asset) => asset.isVideo),
                  isSelected: selected(OrganizeTask.videos),
                  onTap: () => choose(OrganizeTask.videos),
                ),
                row(
                  icon: Icons.movie_filter_rounded,
                  label: l.tr('taskLongVideos'),
                  count: countWhere(
                    (asset) =>
                        asset.isVideo && asset.duration.inSeconds >= 60,
                  ),
                  isSelected: selected(OrganizeTask.longVideos),
                  onTap: () => choose(OrganizeTask.longVideos),
                ),
                sectionLabel(l.tr('taskByMonth').toUpperCase()),
                if (monthList.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
                    child: Text(
                      l.tr('taskNoMonths'),
                      style: AppText.bodyMuted,
                    ),
                  )
                else
                  for (final entry in monthList)
                    row(
                      icon: Icons.calendar_month_rounded,
                      label: formatMonthYear(entry.key, zh: l.isChinese),
                      count: entry.value,
                      isSelected: selected(
                        OrganizeTask.month,
                        month: entry.key,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.app.setTask(
                          OrganizeTask.month,
                          month: entry.key,
                        );
                      },
                    ),
                if (folders.isNotEmpty) ...<Widget>[
                  sectionLabel(l.tr('taskFolders').toUpperCase()),
                  for (final folder in folders)
                    row(
                      icon: Icons.folder_rounded,
                      label: folder.name,
                      count: folderCount[folder.relativePath],
                      isSelected: selected(
                        OrganizeTask.folder,
                        folder: folder.relativePath,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        context.app.setTask(
                          OrganizeTask.folder,
                          folderPath: folder.relativePath,
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showApplyChangesSheet(BuildContext context) async {
  final result = await showAppSheet<ApplyResult>(
    context,
    (sheetContext) => const _ApplyChangesSheet(),
  );
  if (!context.mounted || result == null) return;
  if (result.finished) {
    await _showApplySuccessDialog(context, result);
  } else if (result.totalApplied == 0) {
    showAppSnackBar(context, context.l.tr('applyCanceledMessage'));
  } else if (result.partial) {
    showAppSnackBar(context, context.l.tr('applyPartialMessage'));
  } else if (result.hadError) {
    showAppSnackBar(context, context.l.tr('applyErrorMessage'));
  }
}

class _ApplyChangesSheet extends StatefulWidget {
  const _ApplyChangesSheet();

  @override
  State<_ApplyChangesSheet> createState() => _ApplyChangesSheetState();
}

class _ApplyChangesSheetState extends State<_ApplyChangesSheet> {
  bool _busy = false;

  Future<void> _apply() async {
    setState(() => _busy = true);
    final result = await context.app.applyPendingChanges();
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final moves = controller.pendingMoveCount;
    final deletes = controller.pendingDeleteCount;
    final total = moves + deletes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SheetGrabber(),
        SheetTitle(
          title: l.tr('applyTitle'),
          subtitle: l.tr('applyDescription'),
          trailing: _busy ? null : const SheetCloseButton(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (moves > 0)
                _SummaryBullet(
                  text: l.tr(
                    'applySummaryMove',
                    <String, Object?>{'count': moves},
                  ),
                ),
              if (deletes > 0)
                _SummaryBullet(
                  text: l.tr(
                    'applySummaryDelete',
                    <String, Object?>{'count': deletes},
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
          child: PillButton(
            label: total > 0
                ? l.tr(
                    'applyChangesCount',
                    <String, Object?>{'count': total},
                  )
                : l.tr('applyChanges'),
            expand: true,
            height: 50,
            busy: _busy,
            onPressed: _busy ? null : _apply,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 22, 18),
          child: TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            child: Text(l.tr('dismiss')),
          ),
        ),
      ],
    );
  }
}

class _SummaryBullet extends StatelessWidget {
  const _SummaryBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.text,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            text,
            style: AppText.body.copyWith(color: AppColors.text),
          ),
        ],
      ),
    );
  }
}

Future<void> _showApplySuccessDialog(
  BuildContext context,
  ApplyResult result,
) {
  final l = context.l;
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.74),
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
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
                  l.tr('applySuccessTitle'),
                  textAlign: TextAlign.center,
                  style: AppText.pageTitle.copyWith(fontSize: 25),
                ),
                const SizedBox(height: 8),
                Text(
                  l.tr('applySuccessMessage'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 18),
                if (result.moved > 0)
                  _SummaryBullet(
                    text: l.tr(
                      'movedPhotosCount',
                      <String, Object?>{'count': result.moved},
                    ),
                  ),
                if (result.deleted > 0)
                  _SummaryBullet(
                    text: l.tr(
                      'deletedPhotosCount',
                      <String, Object?>{'count': result.deleted},
                    ),
                  ),
                const SizedBox(height: 20),
                PillButton(
                  label: l.tr('done'),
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

Future<void> showDiscardChangesSheet(BuildContext context) async {
  final controller = context.app;
  final count = controller.pendingChangeCount;
  final l = context.l;
  if (count == 0) {
    await controller.discardPendingChanges();
    if (context.mounted) {
      showAppSnackBar(context, l.tr('discardedMessage'));
    }
    return;
  }
  final confirmed = await showAppConfirmDialog(
    context,
    title: l.tr('cancelOrganizingTitle'),
    message: l.tr(
      'cancelOrganizingDescription',
      <String, Object?>{'count': count},
    ),
    confirmLabel: l.tr(
      'discardChangesCount',
      <String, Object?>{'count': count},
    ),
    cancelLabel: l.tr('dismiss'),
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  await controller.discardPendingChanges();
  if (context.mounted) {
    showAppSnackBar(context, l.tr('discardedMessage'));
  }
}
