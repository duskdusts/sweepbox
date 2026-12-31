import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../models.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';

const String kCreateNewAlbumSentinel = '__create_new_album__';

Future<ManagedAlbum?> showCreateAlbumDialog(
  BuildContext context, {
  bool fromOrganizer = false,
}) {
  return showDialog<ManagedAlbum>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.74),
    builder: (_) => _CreateAlbumDialog(fromOrganizer: fromOrganizer),
  );
}

class _CreateAlbumDialog extends StatefulWidget {
  const _CreateAlbumDialog({required this.fromOrganizer});

  final bool fromOrganizer;

  @override
  State<_CreateAlbumDialog> createState() => _CreateAlbumDialogState();
}

class _CreateAlbumDialogState extends State<_CreateAlbumDialog> {
  final TextEditingController _nameController = TextEditingController();
  bool _linkToGallery = true;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final l = context.l;
    final controller = context.app;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l.tr('albumNameEmpty'));
      return;
    }
    final album = controller.createAlbum(
      name: name,
      linkToGallery: _linkToGallery,
    );
    if (album == null) {
      setState(() => _error = l.tr('albumCreateFailed'));
      return;
    }
    Navigator.of(context).pop(album);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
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
                Text(
                  widget.fromOrganizer
                      ? l.tr('moveToNewAlbumTitle')
                      : l.tr('albumCreateTitle'),
                  style: AppText.pageTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _nameController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  maxLength: 80,
                  decoration: InputDecoration(
                    hintText: widget.fromOrganizer
                        ? l.tr('albumNameHint')
                        : l.tr('newAlbumNameHint'),
                    errorText: _error,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: _linkToGallery,
                  onChanged: (value) =>
                      setState(() => _linkToGallery = value ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.text,
                  checkColor: Colors.black,
                  side: const BorderSide(color: AppColors.dim, width: 1.5),
                  title: Text(
                    l.tr('albumInGallery'),
                    style: AppText.bodyMuted.copyWith(
                      color: AppColors.text,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          foregroundColor: AppColors.muted,
                        ),
                        child: Text(l.tr('cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PillButton(
                        label: l.tr('createButton'),
                        height: 46,
                        onPressed: _submit,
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
  }
}

Future<ManagedAlbum?> showImportAlbumSheet(
  BuildContext context, {
  String? preselectAlbumId,
}) {
  return showAppSheet<ManagedAlbum>(
    context,
    (sheetContext) => _ImportAlbumSheet(
      preselectAlbumId: preselectAlbumId,
    ),
  );
}

class _ImportAlbumSheet extends StatefulWidget {
  const _ImportAlbumSheet({this.preselectAlbumId});

  final String? preselectAlbumId;

  @override
  State<_ImportAlbumSheet> createState() => _ImportAlbumSheetState();
}

class _ImportAlbumSheetState extends State<_ImportAlbumSheet> {
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.preselectAlbumId;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final albums = controller.unmanagedDeviceAlbums;
    if (_selectedId == null ||
        !albums.any((album) => album.id == _selectedId)) {
      _selectedId = null;
    }
    final canImport = _selectedId != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SheetGrabber(),
        SheetTitle(
          title: l.tr('albumImportTitle'),
          subtitle: l.tr('albumImportDescription'),
          trailing: const SheetCloseButton(),
        ),
        if (albums.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
            child: Text(
              l.tr('albumImportEmpty'),
              textAlign: TextAlign.center,
              style: AppText.bodyMuted,
            ),
          )
        else
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              itemCount: albums.length,
              separatorBuilder: (_, __) => const SectionDivider(),
              itemBuilder: (context, index) {
                final album = albums[index];
                final selected = album.id == _selectedId;
                return _SheetAlbumRow(
                  album: album,
                  selected: selected,
                  onTap: () => setState(() => _selectedId = album.id),
                  trailing: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppColors.text : AppColors.dim,
                    size: 22,
                  ),
                );
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: PillButton(
                  label: l.tr('cancel'),
                  variant: PillVariant.ghost,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PillButton(
                  label: l.tr('importButton'),
                  height: 48,
                  onPressed: canImport
                      ? () {
                          DeviceAlbum? chosen;
                          for (final album in albums) {
                            if (album.id == _selectedId) {
                              chosen = album;
                              break;
                            }
                          }
                          if (chosen == null) return;
                          final imported =
                              context.app.importDeviceAlbum(chosen);
                          Navigator.of(context).pop(imported);
                        }
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetAlbumRow extends StatelessWidget {
  const _SheetAlbumRow({
    required this.album,
    required this.selected,
    required this.onTap,
    required this.trailing,
  });

  final DeviceAlbum album;
  final bool selected;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final cover = album.cover;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 52,
                height: 52,
                child: cover != null
                    ? MediaImage(
                        asset: cover,
                        thumbnailSize: 180,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: AppColors.surface,
                        child: const Icon(
                          Icons.photo_album_rounded,
                          color: AppColors.dim,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.l.tr(
                      'photoCount',
                      <String, Object?>{'count': album.count},
                    ),
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet that returns an album id, or [kCreateNewAlbumSentinel] when
/// the "New Album..." row is selected.
Future<String?> showMoveToAlbumSheet(
  BuildContext context, {
  String? currentAlbumId,
}) {
  return showAppSheet<String>(
    context,
    (sheetContext) => _MoveToAlbumSheet(currentAlbumId: currentAlbumId),
  );
}

class _MoveToAlbumSheet extends StatelessWidget {
  const _MoveToAlbumSheet({this.currentAlbumId});

  final String? currentAlbumId;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final albums = controller.albums
        .where((album) => album.id != currentAlbumId)
        .toList(growable: false);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SheetGrabber(),
        SheetTitle(
          title: l.tr('moveToAlbumTitle'),
          subtitle: albums.isEmpty ? l.tr('noAlbumsToMoveTo') : null,
          trailing: const SheetCloseButton(),
        ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: 1 + (albums.isEmpty ? 0 : 1) + albums.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                return InkWell(
                  onTap: () => Navigator.of(context)
                      .pop<String>(kCreateNewAlbumSentinel),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 14,
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceHigh,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          l.tr('newAlbumDots'),
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (albums.isNotEmpty && index == 1) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: SectionDivider(),
                );
              }
              final albumIndex = index - (albums.isEmpty ? 1 : 2);
              return _ManagedAlbumMoveRow(album: albums[albumIndex]);
            },
          ),
        ),
      ],
    );
  }
}

class _ManagedAlbumMoveRow extends StatelessWidget {
  const _ManagedAlbumMoveRow({required this.album});

  final ManagedAlbum album;

  @override
  Widget build(BuildContext context) {
    final controller = context.app;
    final cover = controller.albumCover(album);
    final count = controller.assetsInAlbumCount(album.id);
    return InkWell(
      onTap: () => Navigator.of(context).pop<String>(album.id),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 52,
                height: 52,
                child: cover != null
                    ? MediaImage(
                        asset: cover,
                        thumbnailSize: 180,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: AppColors.surface,
                        child: Icon(
                          album.linkedToGallery
                              ? Icons.photo_album_rounded
                              : Icons.collections_bookmark_rounded,
                          color: AppColors.dim,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.l.tr(
                      'photoCount',
                      <String, Object?>{'count': count},
                    ),
                    style: AppText.caption,
                  ),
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

Future<ManagedAlbum?> pickOrCreateTargetAlbum(
  BuildContext context, {
  String? currentAlbumId,
}) async {
  final choice = await showMoveToAlbumSheet(
    context,
    currentAlbumId: currentAlbumId,
  );
  if (choice == null) return null;
  if (choice == kCreateNewAlbumSentinel) {
    if (!context.mounted) return null;
    return showCreateAlbumDialog(context, fromOrganizer: true);
  }
  if (!context.mounted) return null;
  return context.app.albumById(choice);
}

Future<bool> showRenameAlbumDialog(
  BuildContext context,
  ManagedAlbum album,
) async {
  final changed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.74),
    builder: (_) => _RenameAlbumDialog(album: album),
  );
  return changed ?? false;
}

class _RenameAlbumDialog extends StatefulWidget {
  const _RenameAlbumDialog({required this.album});

  final ManagedAlbum album;

  @override
  State<_RenameAlbumDialog> createState() => _RenameAlbumDialogState();
}

class _RenameAlbumDialogState extends State<_RenameAlbumDialog> {
  late final TextEditingController _nameController =
      TextEditingController(text: widget.album.name);
  bool _renameInGallery = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _renameInGallery = widget.album.linkedToGallery;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = context.l;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l.tr('albumNameEmpty'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await context.app.renameAlbum(
      widget.album.id,
      name,
      renameInGallery: widget.album.linkedToGallery && _renameInGallery,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = l.tr('albumRenameFailed');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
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
                Text(
                  l.tr('renameAlbumTitle'),
                  style: AppText.pageTitle.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _nameController,
                  autofocus: true,
                  enabled: !_busy,
                  maxLength: 80,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: l.tr('renameAlbumHint'),
                    errorText: _error,
                    counterText: '',
                  ),
                ),
                if (widget.album.linkedToGallery) ...<Widget>[
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    value: _renameInGallery,
                    onChanged: _busy
                        ? null
                        : (value) =>
                            setState(() => _renameInGallery = value ?? false),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: AppColors.text,
                    checkColor: Colors.black,
                    side: const BorderSide(
                      color: AppColors.dim,
                      width: 1.5,
                    ),
                    title: Text(
                      l.tr('renameInGallery'),
                      style: AppText.bodyMuted.copyWith(
                        color: AppColors.text,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          foregroundColor: AppColors.muted,
                        ),
                        child: Text(l.tr('cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PillButton(
                        label: l.tr('renameButton'),
                        height: 46,
                        busy: _busy,
                        onPressed: _busy ? null : _submit,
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
  }
}
