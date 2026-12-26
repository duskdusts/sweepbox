import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/l10n.dart';
import '../../services/gallery_service.dart';
import '../../widgets/app_scope.dart';
import '../../widgets/common.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  static const int _pageCount = 6;

  final PageController _pageController = PageController();
  int _page = 0;
  bool _requestingPermission = false;
  bool _remindersValue = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _remindersValue = context.app.remindersEnabled;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _animateTo(int page) {
    if (page < 0 || page >= _pageCount) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() => _animateTo(_page + 1);

  Future<void> _requestPermission() async {
    final controller = context.app;
    if (controller.hasMediaAccess) {
      _next();
      return;
    }
    setState(() => _requestingPermission = true);
    final result = await controller.requestMediaPermission();
    if (!mounted) return;
    setState(() => _requestingPermission = false);
    if (result.isGranted) {
      if (result == MediaPermission.limited) {
        // Stay on the permission page so the limited-access notice and the
        // "Manage" action are visible. The primary button becomes
        // "Continue with selected photos"; tapping it advances.
        return;
      }
      _next();
      return;
    }
    final l = context.l;
    await showAppConfirmDialog(
      context,
      title: l.tr('onboardPermissionDeniedTitle'),
      message: l.tr('onboardPermissionDeniedMessage'),
      confirmLabel: l.tr('onboardPermissionDeniedOk'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      backgroundColor: AppColors.black,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const SizedBox(height: 8),
            _StepDots(count: _pageCount, current: _page),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) => setState(() => _page = index),
                children: <Widget>[
                  _OnboardingPage(
                    child: _StartPage(onNext: _next),
                  ),
                  _OnboardingPage(
                    child: _DemoTrashPage(onNext: _next),
                  ),
                  _OnboardingPage(
                    child: _DemoSortPage(onNext: _next),
                  ),
                  _OnboardingPage(
                    child: _PermissionPage(
                      busy: _requestingPermission,
                      onNext: _requestPermission,
                    ),
                  ),
                  _OnboardingPage(
                    child: _RemindersPage(
                      value: _remindersValue,
                      onChanged: (value) {
                        setState(() => _remindersValue = value);
                        unawaited(context.app.setRemindersEnabled(value));
                      },
                      onNext: _next,
                    ),
                  ),
                  _OnboardingPage(
                    child: _FinishPage(
                      onFinish: () => context.app.completeOnboarding(),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _animateTo(_page - 1),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.dim,
                      ),
                      child: Text(l.tr('back')),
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

class _StepDots extends StatelessWidget {
  const _StepDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(count, (index) {
        final selected = index == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: selected ? 22 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: selected ? AppColors.text : AppColors.faint,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

class _StartPage extends StatelessWidget {
  const _StartPage({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 42, 28, 20),
            child: Column(
              children: <Widget>[
                Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        AppColors.text.withOpacity(0.13),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const SweepBoxMark(size: 96),
                ),
                const SizedBox(height: 28),
                Text(
                  l.tr('onboardWelcomeTitle'),
                  textAlign: TextAlign.center,
                  style: AppText.display.copyWith(fontSize: 30, height: 1.15),
                ),
                const SizedBox(height: 18),
                Text(
                  l.tr('onboardWelcomeSubtitle'),
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(
                    fontSize: 16,
                    height: 1.45,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l.tr('onboardWelcomeMessage'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted.copyWith(fontSize: 13.5),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: l.tr('onboardLearnHow'),
            onPressed: onNext,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _DemoHeader extends StatelessWidget {
  const _DemoHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 0),
      child: Column(
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.display.copyWith(fontSize: 28, height: 1.15),
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppText.bodyMuted.copyWith(fontSize: 14.5),
          ),
        ],
      ),
    );
  }
}

class _PlaceholderPhoto extends StatelessWidget {
  const _PlaceholderPhoto();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFF355C7D),
              Color(0xFF6C5B7B),
              Color(0xFFC06C84),
            ],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withOpacity(0.55),
              blurRadius: 30,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned(
              left: 22,
              top: 26,
              child: Icon(
                Icons.wb_sunny_rounded,
                color: Colors.white.withOpacity(0.8),
                size: 46,
              ),
            ),
            Positioned(
              left: -20,
              right: -20,
              bottom: -30,
              child: Icon(
                Icons.landscape_rounded,
                color: Colors.black.withOpacity(0.32),
                size: 220,
              ),
            ),
            Positioned(
              left: 16,
              bottom: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  '12.3 MB  ·  Oct 4, 2021',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoTrashPage extends StatefulWidget {
  const _DemoTrashPage({required this.onNext});

  final VoidCallback onNext;

  @override
  State<_DemoTrashPage> createState() => _DemoTrashPageState();
}

class _DemoTrashPageState extends State<_DemoTrashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: <Widget>[
        _DemoHeader(
          title: l.tr('onboardDemoTrashTitle'),
          subtitle: l.tr('onboardDemoTrashSubtitle'),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = math.min(220.0, constraints.maxWidth * 0.6);
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final phase = _controller.value;
                  final travel = phase < 0.55
                      ? Curves.easeInOutCubic.transform(phase / 0.55)
                      : 0.0;
                  final fadeOut = phase > 0.55
                      ? (phase - 0.55) / 0.15
                      : 0.0;
                  final resetFade = phase > 0.78
                      ? ((phase - 0.78) / 0.22).clamp(0.0, 1.0)
                      : 0.0;
                  final opacity = phase > 0.78
                      ? resetFade
                      : (1 - fadeOut.clamp(0.0, 1.0));
                  final offsetY = -travel * cardWidth * 0.65;
                  return Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Positioned(
                        top: 10,
                        child: Opacity(
                          opacity: phase > 0.72 ? 1 : 0.35,
                          child: Column(
                            children: <Widget>[
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withOpacity(0.16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.danger.withOpacity(0.35),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.dangerText,
                                  size: 36,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                l.tr('trash'),
                                style: AppText.sectionLabel,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Center(
                          child: Transform.translate(
                            offset: Offset(0, offsetY),
                            child: Opacity(
                              opacity: opacity.clamp(0.0, 1.0),
                              child: SizedBox(
                                width: cardWidth,
                                child: const _PlaceholderPhoto(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 22,
                        child: Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 30,
                          color: AppColors.text.withOpacity(0.65),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: l.tr('onboardGotIt'),
            onPressed: widget.onNext,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _DemoSortPage extends StatefulWidget {
  const _DemoSortPage({required this.onNext});

  final VoidCallback onNext;

  @override
  State<_DemoSortPage> createState() => _DemoSortPageState();
}

class _DemoSortPageState extends State<_DemoSortPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: <Widget>[
        _DemoHeader(
          title: l.tr('onboardDemoSortTitle'),
          subtitle: l.tr('onboardDemoSortSubtitle'),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = math.min(220.0, constraints.maxWidth * 0.58);
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final phase = _controller.value;
                  final travel = phase < 0.45
                      ? Curves.easeInOutCubic.transform(phase / 0.45)
                      : 0.0;
                  final fade = phase > 0.45
                      ? ((phase - 0.45) / 0.15).clamp(0.0, 1.0)
                      : 0.0;
                  final returnFade = phase > 0.78
                      ? ((phase - 0.78) / 0.22).clamp(0.0, 1.0)
                      : 0.0;
                  final opacity = phase > 0.78
                      ? returnFade
                      : 1 - fade;
                  final offset = Offset(
                    travel * cardWidth * 0.28,
                    travel * cardWidth * 0.52,
                  );
                  final selected = phase > 0.38;
                  return Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Positioned(
                        top: 12,
                        child: Transform.translate(
                          offset: Offset(offset.dx, offset.dy - travel * 10),
                          child: Transform.rotate(
                            angle: -travel * 0.04,
                            child: Opacity(
                              opacity: opacity.clamp(0.0, 1.0),
                              child: SizedBox(
                                width: cardWidth,
                                child: const _PlaceholderPhoto(),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 30,
                        child: Center(
                          child: Wrap(
                            spacing: 8,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              _DemoAlbumChip(
                                label: 'Trips',
                                selected: selected,
                              ),
                              const _DemoAlbumChip(
                                label: 'Family',
                                selected: false,
                              ),
                              const _DemoAlbumChip(
                                label: 'Notes',
                                selected: false,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (phase > 0.5)
                        Positioned(
                          bottom: 92,
                          child: Opacity(
                            opacity: phase > 0.66 ? 0 : 1,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.text,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: l.tr('onboardOkay'),
            onPressed: widget.onNext,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _DemoAlbumChip extends StatelessWidget {
  const _DemoAlbumChip({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? AppColors.text : AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? AppColors.text : AppColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.black : AppColors.text,
        ),
      ),
    );
  }
}

class _PermissionPage extends StatelessWidget {
  const _PermissionPage({
    required this.busy,
    required this.onNext,
  });

  final bool busy;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    final granted = controller.hasMediaAccess;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 42, 28, 20),
            child: Column(
              children: <Widget>[
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    size: 42,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 30),
                Text(
                  l.tr('onboardPermissionsTitle'),
                  textAlign: TextAlign.center,
                  style: AppText.display.copyWith(fontSize: 28, height: 1.16),
                ),
                const SizedBox(height: 14),
                Text(
                  l.tr('onboardPermissionsExplain'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted.copyWith(fontSize: 14.5, height: 1.5),
                ),
                const SizedBox(height: 20),
                if (granted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            controller.limitedAccess
                                ? l.tr('onboardPermissionsLimited')
                                : l.tr('onboardPermissionsGranted'),
                            style: AppText.caption.copyWith(
                              color: AppColors.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (granted && controller.limitedAccess) ...<Widget>[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: controller.manageLimitedAccess,
                    child: Text(l.tr('onboardManageAccess')),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: granted
                ? l.tr(
                    controller.limitedAccess
                        ? 'onboardContinueLimited'
                        : 'onboardContinue',
                  )
                : l.tr('onboardAllowMediaAccess'),
            onPressed: busy ? null : onNext,
            busy: busy,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _RemindersPage extends StatelessWidget {
  const _RemindersPage({
    required this.value,
    required this.onChanged,
    required this.onNext,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 34, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  width: 78,
                  height: 78,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    size: 34,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 26),
                Text(
                  l.tr('onboardRemindersTitle'),
                  textAlign: TextAlign.center,
                  style: AppText.display.copyWith(fontSize: 28, height: 1.16),
                ),
                const SizedBox(height: 10),
                Text(
                  l.tr('onboardRemindersIntro'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 26),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.sheet,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: <Widget>[
                      _ReminderRow(
                        icon: Icons.calendar_month_rounded,
                        title: l.tr('onboardRemindersMonthlyTitle'),
                        body: l.tr('onboardRemindersMonthlyDescription'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 72, right: 20),
                        child: SectionDivider(),
                      ),
                      _ReminderRow(
                        icon: Icons.history_rounded,
                        title: l.tr('onboardRemindersOnThisDayTitle'),
                        body: l.tr('onboardRemindersOnThisDayDescription'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l.tr('onboardRemindersToggle'),
                          style: AppText.body,
                        ),
                      ),
                      Switch.adaptive(
                        value: value,
                        activeColor: Colors.black,
                        activeTrackColor: AppColors.text,
                        onChanged: onChanged,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: l.tr('onboardContinue'),
            onPressed: onNext,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: AppColors.text),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(body, style: AppText.bodyMuted.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FinishPage extends StatelessWidget {
  const _FinishPage({required this.onFinish});

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 34, 24, 16),
            child: Column(
              children: <Widget>[
                const SweepBoxMark(size: 78),
                const SizedBox(height: 26),
                Text(
                  l.tr('onboardFinishTitle'),
                  style: AppText.display.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 12),
                Text(
                  l.tr('onboardFinishMessage'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted.copyWith(height: 1.5),
                ),
                const SizedBox(height: 34),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: BoxDecoration(
                    color: AppColors.sheet,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.text,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${l.tr('onboardStatsApple')} · ${l.tr('onboardStatsEditorsPick')}',
                              textAlign: TextAlign.center,
                              style: AppText.body.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 26,
                          vertical: 18,
                        ),
                        child: SectionDivider(),
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _Stat(
                              value: l.tr('onboardStatsReviewsValue'),
                              label: l.tr('onboardStatsReviews'),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 44,
                            color: AppColors.border,
                          ),
                          Expanded(
                            child: _Stat(
                              value: l.tr('onboardStatsDownloadsValue'),
                              label: l.tr('onboardStatsDownloads'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List<Widget>.generate(
                    5,
                    (_) => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        Icons.star_rounded,
                        color: AppColors.text,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
          child: PillButton(
            label: l.tr('onboardGetStarted'),
            onPressed: onFinish,
            expand: true,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: AppText.pageTitle.copyWith(fontSize: 23),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}
