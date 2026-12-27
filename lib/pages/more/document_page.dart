import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../widgets/common.dart';

enum DocumentKind { faq, privacy, terms }

class _DocSection {
  const _DocSection(this.title, this.body);

  final String title;
  final String body;
}

class DocumentPage extends StatelessWidget {
  const DocumentPage({super.key, required this.kind});

  final DocumentKind kind;

  String _title(AppLocalizations l) {
    return switch (kind) {
      DocumentKind.faq => l.tr('faqTitle'),
      DocumentKind.privacy => l.tr('privacyTitle'),
      DocumentKind.terms => l.tr('termsTitle'),
    };
  }

  List<_DocSection> _sections(bool zh) {
    switch (kind) {
      case DocumentKind.faq:
        return zh ? _faqZh : _faqEn;
      case DocumentKind.privacy:
        return zh ? _privacyZh : _privacyEn;
      case DocumentKind.terms:
        return zh ? _termsZh : _termsEn;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final sections = _sections(l.isChinese);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: l.tr('back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      _title(l),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.pageTitle.copyWith(fontSize: 21),
                    ),
                  ),
                  const SizedBox(width: 42),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
                children: <Widget>[
                  for (final section in sections) ...<Widget>[
                    Text(
                      section.title,
                      style: AppText.pageTitle.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 9),
                    SelectableText(
                      section.body,
                      style: AppText.bodyMuted.copyWith(
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const List<_DocSection> _faqEn = <_DocSection>[
  _DocSection(
    'Trashing photos',
    'Swipe up on a photo to mark it for deletion. It disappears from Unsorted and appears in Trash, but the file in your gallery stays until you apply the change or use Delete All Photos in Trash. Android shows its own confirmation before anything is removed permanently.',
  ),
  _DocSection(
    'Organizing photos',
    'Swipe left or right to compare photos, swipe down to favorite one, or tap an album at the bottom to sort the current photo. Pending moves and deletions are shown above the photo and can be undone with the arrow at the top left.',
  ),
  _DocSection(
    'Albums and the gallery',
    'Albums you create are stored as folders under Pictures/SweepBox in Android Gallery. Imported albums keep their existing gallery folder. "Apply Changes" moves the original files into the selected folder. Removing an album from SweepBox leaves the gallery folder untouched.',
  ),
  _DocSection(
    'Favorites',
    'Favorites are shown under Photos › Favorites and are also written to the system gallery favorite flag when Android allows it. Favoriting a photo while organizing takes it out of the unsorted queue; unfavoriting it returns it to the queue unless it is in an album.',
  ),
  _DocSection(
    'Smart views',
    'Tap the title at the top of Organize to switch between all unsorted photos, recent photos, screenshots, videos, long videos, On This Day memories, month views, folders, and duplicate groups. Duplicates use an on-device perceptual hash; no network service is involved.',
  ),
  _DocSection(
    'Privacy and cloud',
    'SweepBox is local-only. It does not create an account, upload photos, or include analytics or advertising.',
  ),
  _DocSection(
    'Premium',
    'The Premium page is a UI demonstration. "Subscribing" only unlocks the local demo state; no real payment is taken. The app never charges your card or contacts a store billing service.',
  ),
];

const List<_DocSection> _faqZh = <_DocSection>[
  _DocSection(
    '移入回收站',
    '在照片上向上滑动即可标记为待删除。照片会从未分类中消失并出现在回收站里，但系统相册中的文件仍会保留，直到你应用更改或在回收站中点击「删除全部照片」。永久删除前，Android 会显示系统确认提示。',
  ),
  _DocSection(
    '整理照片',
    '左右滑动可以比较相邻照片，向下滑动可收藏当前照片，点击底部的相册可将当前照片分类。待处理的移动和删除会显示在照片上方，也可以通过左上角的箭头撤销。',
  ),
  _DocSection(
    '相册与系统相册',
    '在 SweepBox 中新建的相册会作为文件夹保存在安卓相册的 Pictures/SweepBox 下；导入的相册会保留原有的系统相册文件夹。点击「应用更改」后，原始文件会被移动到选中的文件夹。从 SweepBox 移除相册不会删除系统相册中的文件夹。',
  ),
  _DocSection(
    '收藏',
    '收藏会显示在「照片 › 收藏」中，并在 Android 允许时同步写入系统相册的收藏标记。整理时收藏一张照片会把它移出未分类队列；取消收藏后，只要它不在相册中，就会回到未分类。',
  ),
  _DocSection(
    '智能视图',
    '点击整理页顶部的标题，可以在所有未分类、最近的照片、截图、视频、长视频、往年今日、按月、文件夹和重复照片分组之间切换。重复照片使用设备端感知哈希判断，不需要联网。',
  ),
  _DocSection(
    '隐私与云端',
    'SweepBox 完全在本机运行，不创建账号、不上传照片，也不包含统计或广告 SDK。',
  ),
  _DocSection(
    '高级版',
    '高级版页面仅用于演示界面。点击「订阅」只会更改本地演示状态，不会产生真实扣费，也不会连接应用商店的结算服务。',
  ),
];

const List<_DocSection> _privacyEn = <_DocSection>[
  _DocSection(
    'Overview',
    'SweepBox is a source-available, offline photo organizer. It does not operate a server and does not collect personal information.',
  ),
  _DocSection(
    'Photos and media access',
    'Media permission is used only on this device to display your library, create thumbnails, and organize photos and videos. Media is never uploaded, transmitted, or sold. Moves and deletions are carried out through Android MediaStore only after you confirm them.',
  ),
  _DocSection(
    'Local data',
    'The app saves SweepBox albums, memberships, favorite flags, preferences, and pending changes locally. Clearing app data or uninstalling the app removes these records. Your original photos remain in the gallery unless you explicitly delete them.',
  ),
  _DocSection(
    'Third parties',
    'This build contains no analytics, advertising, or tracking SDKs. Photos and videos are processed only on your device.',
  ),
];

const List<_DocSection> _privacyZh = <_DocSection>[
  _DocSection(
    '概述',
    'SweepBox 是一个源码可用（source-available）的离线照片整理工具。它不运营服务器，也不会收集个人信息。',
  ),
  _DocSection(
    '照片与媒体权限',
    '媒体权限只用于在本设备上显示媒体库、生成缩略图以及整理照片和视频。照片和视频不会被上传、传输或出售。移动和删除操作只会在你确认后通过 Android MediaStore 执行。',
  ),
  _DocSection(
    '本地数据',
    '应用会在本地保存 SweepBox 相册、成员关系、收藏标记、偏好设置和待处理更改。清除应用数据或卸载应用后，这些记录会被删除。除非你明确删除，否则原始照片仍保留在系统相册中。',
  ),
  _DocSection(
    '第三方',
    '此版本不包含统计、广告或追踪 SDK。照片和视频只会在你的设备上处理。',
  ),
];

const List<_DocSection> _termsEn = <_DocSection>[
  _DocSection(
    'Source-available project',
    'SweepBox is an independent source-available project released under the MIT + NO CLAUDE License (MITNC-1.0), not an OSI open-source license. The license excludes Anthropic, PBC, its affiliates, and related agents or systems from using the Work. It is not affiliated with, endorsed by, or connected to any third-party commercial photo organizer. Third-party product names and marks belong to their respective owners.',
  ),
  _DocSection(
    'Media operations',
    'You are responsible for choosing which photos to move, favorite, or delete. Deletions are permanent after Android confirms them. Always keep a backup of anything important. The app attempts to show a system confirmation before destructive actions.',
  ),
  _DocSection(
    'Premium',
    'Subscriptions in this build are simulated for demonstration. No payment is taken, no store billing is used, and no paid entitlement is created. The Premium page can be dismissed at any time.',
  ),
  _DocSection(
    'Warranty',
    'The software is provided "as is", without warranty of any kind. Use it at your own risk. See the LICENSE file in the source repository for the full license terms.',
  ),
];

const List<_DocSection> _termsZh = <_DocSection>[
  _DocSection(
    '源码可用项目',
    'SweepBox 是一个独立的源码可用项目，使用 MIT + NO CLAUDE License（MITNC-1.0）发布，而不是 OSI 开源许可证。该许可证排除 Anthropic, PBC、其关联方及相关代理或系统对本作品的使用。它与任何第三方商业照片整理应用均无关联，也不受其认可。第三方产品名称及标识归各自权利人所有。',
  ),
  _DocSection(
    '媒体操作',
    '你需要自行决定移动、收藏或删除哪些照片。Android 确认后的删除是永久的，请始终备份重要内容。应用会在执行破坏性操作前尽量显示系统确认。',
  ),
  _DocSection(
    '高级版',
    '此版本中的订阅仅用于演示，不会产生真实扣费，不使用应用商店结算，也不会创建付费权益。高级版页面可随时关闭。',
  ),
  _DocSection(
    '免责声明',
    '本软件按“原样”提供，不附带任何担保。使用风险由你自行承担。完整许可条款见源码仓库中的 LICENSE 文件。',
  ),
];
