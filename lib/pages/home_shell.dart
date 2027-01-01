import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/l10n.dart';
import '../models.dart';
import '../widgets/app_scope.dart';
import 'albums/albums_page.dart';
import 'more/more_page.dart';
import 'organize/organize_page.dart';
import 'photos/photos_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = <Widget>[
      OrganizePage(onOpenPhotos: () => _setTab(1)),
      const PhotosPage(),
      AlbumsPage(onOpenFolder: _openFolderInOrganizer),
      const MorePage(),
    ];
  }

  void _openFolderInOrganizer(String relativePath) {
    context.app.setTask(
      OrganizeTask.folder,
      folderPath: relativePath,
    );
    _setTab(0);
  }

  void _setTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.app;
    return Scaffold(
      backgroundColor: AppColors.black,
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: _BottomNav(
        index: _index,
        pendingChanges: controller.pendingChangeCount,
        onChanged: _setTab,
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.key,
    required this.icon,
    required this.label,
  });

  final String key;
  final IconData icon;
  final String label;
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.pendingChanges,
    required this.onChanged,
  });

  final int index;
  final int pendingChanges;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final items = <_NavItem>[
      _NavItem(
          key: 'nav_organize',
          icon: Icons.auto_awesome_motion_rounded,
          label: l.tr('tabOrganize')),
      _NavItem(
          key: 'nav_photos',
          icon: Icons.grid_view_rounded,
          label: l.tr('tabPhotos')),
      _NavItem(
          key: 'nav_albums',
          icon: Icons.photo_album_rounded,
          label: l.tr('tabAlbums')),
      _NavItem(
          key: 'nav_more',
          icon: Icons.more_horiz_rounded,
          label: l.tr('tabMore')),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.sheet,
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    item: items[i],
                    active: index == i,
                    badge: i == 0 && pendingChanges > 0 ? pendingChanges : null,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.active,
    required this.badge,
    required this.onTap,
  });

  final _NavItem item;
  final bool active;
  final int? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.text : AppColors.dim;
    return Tooltip(
      message: item.label,
      child: InkWell(
        key: ValueKey<String>(item.key),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Icon(item.icon, size: 23, color: color),
                if (badge != null)
                  Positioned(
                    right: -12,
                    top: -6,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 17),
                      height: 17,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: AppColors.sheet,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badge! > 99 ? '99+' : '$badge',
                        style: const TextStyle(
                          fontSize: 9,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.1,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
