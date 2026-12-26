import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../services/device_storage_service.dart';
import '../../utils/links.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import '../organize/organize_sheets.dart';
import 'document_page.dart';
import 'premium_page.dart';

class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  String _version = '';
  DeviceStorageInfo? _storage;

  @override
  void initState() {
    super.initState();
    unawaited(_loadInfo());
  }

  Future<void> _loadInfo() async {
    String version = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.buildNumber.isEmpty
          ? info.version
          : '${info.version} (${info.buildNumber})';
    } catch (_) {
      version = '';
    }
    final storage = await loadDeviceStorageInfo();
    if (!mounted) return;
    setState(() {
      _version = version;
      _storage = storage;
    });
  }

  Future<void> _openLanguageSheet() async {
    final l = context.l;
    final controller = context.app;
    await showAppSheet<void>(
      context,
      (sheetContext) {
        final options = <String, String>{
          'system': l.tr('languageSystem'),
          'en': l.tr('languageEnglish'),
          'zh': l.tr('languageChinese'),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SheetGrabber(),
            SheetTitle(
              title: l.tr('languageLabel'),
              trailing: const SheetCloseButton(),
            ),
            for (final entry in options.entries)
              InkWell(
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(controller.setLanguagePreference(entry.key));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 15,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          entry.value,
                          style: AppText.body.copyWith(
                            fontWeight: controller.languagePreference ==
                                    entry.key
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      Icon(
                        controller.languagePreference == entry.key
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 22,
                        color: controller.languagePreference == entry.key
                            ? AppColors.text
                            : AppColors.dim,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Future<void> _resetData() async {
    final l = context.l;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.tr('resetData'),
      message: l.tr('resetDataConfirm'),
      confirmLabel: l.tr('resetDataButton'),
      cancelLabel: l.tr('cancel'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.app.resetLocalData();
    if (!mounted) return;
    showAppSnackBar(context, l.tr('resetDone'));
  }

  Future<void> _toggleReminders(bool value) async {
    final controller = context.app;
    await controller.setRemindersEnabled(value);
    if (!mounted) return;
    showAppSnackBar(
      context,
      context.l.tr(value ? 'remindersEnabledToast' : 'remindersDisabledToast'),
    );
  }

  void _openPremium() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PremiumPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final freeStorage = _storage == null
        ? l.tr('primaryStorageUnknown')
        : l.tr(
            'primaryStorageFree',
            <String, Object?>{
              'size': formatStorageSize(_storage!.freeBytes),
            },
          );
    final languageLabel = switch (controller.languagePreference) {
      'en' => l.tr('languageEnglish'),
      'zh' => l.tr('languageChinese'),
      _ => l.tr('languageSystem'),
    };
    final photoAccessLabel = controller.limitedAccess
        ? l.tr('onboardPermissionsLimited')
        : controller.hasMediaAccess
            ? l.tr('onboardPermissionsGranted')
            : l.tr('accessTitle');

    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 34),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
                child: Text(
                  l.tr('titleMore'),
                  style: AppText.headerSmall.copyWith(
                    fontSize: 17.5,
                    letterSpacing: l.isChinese ? 1.2 : 3.4,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Column(
                  children: <Widget>[
                    const SweepBoxMark(size: 72),
                    const SizedBox(height: 12),
                    Text(
                      l.tr('appDescription'),
                      style: AppText.caption.copyWith(
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        PillButton(
                          label: l.tr('shareButton'),
                          variant: PillVariant.secondary,
                          height: 40,
                          icon: Icons.ios_share_rounded,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          onPressed: () => shareAppText(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
                child: PressableScale(
                  onTap: _openPremium,
                  scale: 0.98,
                  child: Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.premium.withOpacity(0.28),
                      ),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          Color(0xFF2B2515),
                          Color(0xFF1A1A1A),
                        ],
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.premium.withOpacity(0.13),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.premium,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                l.tr('premiumLabel'),
                                style: AppText.body.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l.tr(
                                  controller.premium
                                      ? 'premiumSubtitleActive'
                                      : 'premiumSubtitleFree',
                                ),
                                style: AppText.caption.copyWith(
                                  color: controller.premium
                                      ? AppColors.premium
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _SectionLabel(l.tr('storageSection')),
              _SettingsGroup(
                children: <Widget>[
                  _SettingsRow(
                    icon: Icons.smartphone_rounded,
                    title: l.tr('primaryStorage'),
                    trailingText: freeStorage,
                    showChevron: false,
                  ),
                  _SettingsRow(
                    icon: Icons.sd_card_rounded,
                    title: l.tr('sdCardStorage'),
                    subtitle: l.tr('sdCardSubtitle'),
                    onTap: () => showAppSnackBar(
                      context,
                      l.tr('sdCardComingSoon'),
                    ),
                  ),
                ],
              ),
              _SectionLabel(l.tr('appSection')),
              _SettingsGroup(
                children: <Widget>[
                  _SettingsRow(
                    icon: Icons.info_outline_rounded,
                    title: l.tr('versionLabel'),
                    trailingText: _version.isEmpty ? '—' : _version,
                    showChevron: false,
                  ),
                  _SettingsRow(
                    icon: Icons.photo_library_outlined,
                    title: l.tr('photoAccessLabel'),
                    subtitle: photoAccessLabel,
                    trailingText: controller.limitedAccess
                        ? l.tr('onboardManageAccess')
                        : null,
                    onTap: controller.limitedAccess
                        ? () => unawaited(controller.manageLimitedAccess())
                        : controller.openSystemSettings,
                  ),
                  _SettingsRow(
                    icon: Icons.help_outline_rounded,
                    title: l.tr('instructionsLabel'),
                    onTap: () => showInstructionsSheet(context),
                  ),
                  _SettingsRow(
                    icon: Icons.ios_share_rounded,
                    title: l.tr('shareSweepBox'),
                    onTap: () => shareAppText(context),
                  ),
                ],
              ),
              _SectionLabel(l.tr('preferencesSection')),
              _SettingsGroup(
                children: <Widget>[
                  _SettingsRow(
                    icon: Icons.language_rounded,
                    title: l.tr('languageLabel'),
                    trailingText: languageLabel,
                    onTap: _openLanguageSheet,
                  ),
                  _SettingsRow(
                    icon: Icons.notifications_none_rounded,
                    title: l.tr('remindersLabel'),
                    subtitle: l.tr('remindersDescription'),
                    trailingWidget: Switch.adaptive(
                      value: controller.remindersEnabled,
                      onChanged: _toggleReminders,
                      activeColor: Colors.black,
                      activeTrackColor: AppColors.text,
                    ),
                  ),
                  _SettingsRow(
                    icon: Icons.restart_alt_rounded,
                    title: l.tr('replayOnboarding'),
                    onTap: () => unawaited(controller.replayOnboarding()),
                  ),
                ],
              ),
              _SectionLabel(l.tr('documentsSection')),
              _SettingsGroup(
                children: <Widget>[
                  _SettingsRow(
                    icon: Icons.description_outlined,
                    title: l.tr('termsLabel'),
                    onTap: () => _openDocument(DocumentKind.terms),
                  ),
                  _SettingsRow(
                    icon: Icons.privacy_tip_outlined,
                    title: l.tr('privacyLabel'),
                    onTap: () => _openDocument(DocumentKind.privacy),
                  ),
                  _SettingsRow(
                    icon: Icons.quiz_outlined,
                    title: l.tr('faqLabel'),
                    onTap: () => _openDocument(DocumentKind.faq),
                  ),
                ],
              ),
              _SectionLabel(l.tr('dataSection')),
              _SettingsGroup(
                children: <Widget>[
                  _SettingsRow(
                    icon: Icons.delete_forever_rounded,
                    title: l.tr('resetData'),
                    destructive: true,
                    onTap: _resetData,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                l.tr('madeWith'),
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(color: AppColors.dim),
              ),
              const SizedBox(height: 6),
              Text(
                l.tr('unofficialBuild'),
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(
                  color: AppColors.faint,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDocument(DocumentKind kind) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DocumentPage(kind: kind),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 9),
      child: Text(text, style: AppText.sectionLabel),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          const Padding(
            padding: EdgeInsets.only(left: 68),
            child: SectionDivider(color: AppColors.border),
          ),
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Material(
        color: AppColors.sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: items),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailingWidget,
    this.onTap,
    this.destructive = false,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailingWidget;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
              size: 19,
              color: destructive ? AppColors.dangerText : AppColors.text,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppText.body.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: destructive ? AppColors.dangerText : AppColors.text,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          if (trailingWidget != null) ...<Widget>[
            const SizedBox(width: 8),
            trailingWidget!,
          ] else if (trailingText != null) ...<Widget>[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(
                trailingText!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AppText.caption.copyWith(color: AppColors.muted),
              ),
            ),
          ],
          if (onTap != null && showChevron) ...<Widget>[
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.dim,
              size: 20,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}
