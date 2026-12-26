import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';
import 'document_page.dart';

enum _Plan { weekly, yearly }

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  _Plan _plan = _Plan.yearly;
  bool _freeTrial = true;
  bool _busy = false;

  String _priceFor(_Plan plan) => plan == _Plan.yearly ? r'$49.99' : r'$4.99';

  String _periodFor(AppLocalizations l, _Plan plan) =>
      l.tr(plan == _Plan.yearly ? 'perYear' : 'perWeek');

  Future<void> _subscribe() async {
    if (_busy) return;
    setState(() => _busy = true);
    final controller = context.app;
    await controller.setPremium(true);
    if (!mounted) return;
    setState(() => _busy = false);
    final l = context.l;
    await showAppConfirmDialog(
      context,
      title: l.tr('subscribeSuccessTitle'),
      message:
          '${l.tr('subscribeSuccessMessage')}\n\n${l.tr('demoModeNotice')}',
      confirmLabel: l.tr('done'),
    );
  }

  Future<void> _restore() async {
    if (_busy) return;
    final l = context.l;
    final controller = context.app;
    if (controller.premium) {
      await showAppConfirmDialog(
        context,
        title: l.tr('restoreSuccessTitle'),
        message: l.tr('restoreSuccessMessage'),
        confirmLabel: l.tr('done'),
      );
      return;
    }
    await showAppConfirmDialog(
      context,
      title: l.tr('restoreNotFoundTitle'),
      message: l.tr('restoreNotFoundMessage'),
      confirmLabel: l.tr('ok'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final price = _priceFor(_plan);
    final period = _periodFor(l, _plan);
    final priceText = _freeTrial
        ? l.tr(
            'priceWithTrial',
            <String, Object?>{
              'days': '7',
              'price': price,
              'period': period,
            },
          )
        : l.tr(
            'priceNoTrial',
            <String, Object?>{'price': price, 'period': period},
          );
    final planName = l.tr(
      _plan == _Plan.yearly ? 'planYearly' : 'planWeekly',
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: l.tr('close'),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _busy ? null : _restore,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.muted,
                    ),
                    child: Text(l.tr('restoreButton')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 2, 22, 16),
                child: Column(
                  children: <Widget>[
                    const SizedBox(height: 4),
                    const SweepBoxMark(size: 62),
                    const SizedBox(height: 16),
                    Text(
                      l.tr('premiumPageLabel'),
                      style: AppText.sectionLabel.copyWith(
                        color: AppColors.premium,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l.tr('premiumPageTitle'),
                      textAlign: TextAlign.center,
                      style: AppText.display.copyWith(fontSize: 30),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sheet,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: <Widget>[
                          _BenefitRow(
                            label: l.tr('benefitUnlimitedOrganization'),
                          ),
                          const SizedBox(height: 12),
                          _BenefitRow(label: l.tr('benefitAllFeatures')),
                          const SizedBox(height: 12),
                          _BenefitRow(label: l.tr('benefitNoAds')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l.tr('choosePlan'),
                        style: AppText.pageTitle.copyWith(fontSize: 21),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 140,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(
                            child: _PlanCard(
                              title: l.tr('planWeekly'),
                              price: r'$4.99',
                              period: l.tr('perWeek'),
                              selected: _plan == _Plan.weekly,
                              badge: null,
                              onTap: () =>
                                  setState(() => _plan = _Plan.weekly),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _PlanCard(
                              title: l.tr('planYearly'),
                              price: r'$49.99',
                              period: l.tr('perYear'),
                              selected: _plan == _Plan.yearly,
                              badge: l.tr('yearlySavings'),
                              onTap: () =>
                                  setState(() => _plan = _Plan.yearly),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  l.tr('freeTrialTitle'),
                                  style: AppText.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  l.tr(
                                    _freeTrial
                                        ? 'freeTrialEnabled'
                                        : 'freeTrialSubtitle',
                                  ),
                                  style: AppText.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: _freeTrial,
                            onChanged: (value) =>
                                setState(() => _freeTrial = value),
                            activeColor: Colors.black,
                            activeTrackColor: AppColors.text,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      priceText,
                      textAlign: TextAlign.center,
                      style: AppText.body.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${l.tr('autoRenewable')} ${l.tr('cancelAnytime')}',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l.tr('demoModeNotice'),
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(
                        color: AppColors.dim,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.border),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PillButton(
                    label: _freeTrial
                        ? l.tr('tryForFree')
                        : l.tr('continueButton'),
                    expand: true,
                    height: 52,
                    busy: _busy,
                    onPressed: _busy ? null : _subscribe,
                  ),
                  if (controller.premium) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      l.tr(
                        'premiumSubtitleActive',
                      ),
                      style: AppText.caption.copyWith(
                        color: AppColors.premium,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      Text(
                        '$planName · $price ${l.tr('termsApply')}',
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const DocumentPage(
                                kind: DocumentKind.terms,
                              ),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.muted,
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle: const TextStyle(
                            fontSize: 11,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        child: Text(l.tr('termsLabel')),
                      ),
                    ],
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

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: AppColors.text,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_rounded,
            size: 16,
            color: Colors.black,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: AppText.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.period,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final String title;
  final String price;
  final String period;
  final bool selected;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      scale: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceHigh : AppColors.sheet,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.text : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: AppText.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? AppColors.text : AppColors.dim,
                ),
              ],
            ),
            const Spacer(),
            Text(
              price,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.pageTitle.copyWith(
                fontSize: 21,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              period,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(fontSize: 10.5),
            ),
            const SizedBox(height: 7),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.premium.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.premium,
                  ),
                ),
              )
            else
              const SizedBox(height: 21),
          ],
        ),
      ),
    );
  }
}
