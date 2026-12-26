import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_theme.dart';
import 'core/l10n.dart';
import 'pages/home_shell.dart';
import 'pages/onboarding/onboarding_flow.dart';
import 'services/gallery_service.dart';
import 'state/app_controller.dart';
import 'widgets/app_scope.dart';
import 'widgets/common.dart';

class SweepBoxApp extends StatefulWidget {
  const SweepBoxApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<SweepBoxApp> createState() => _SweepBoxAppState();
}

class _SweepBoxAppState extends State<SweepBoxApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final controller = widget.controller;
    if (controller.initialized && controller.onboardingDone) {
      unawaited(controller.handleAppResume());
    }
  }

  Locale? _localeFor(String preference) {
    return switch (preference) {
      'zh' => const Locale('zh'),
      'en' => const Locale('en'),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AppScope(
      controller: controller,
      child: ValueListenableBuilder<String>(
        valueListenable: controller.languageListenable,
        builder: (context, language, _) {
          return MaterialApp(
            title: 'SweepBox',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            locale: _localeFor(language),
            supportedLocales: const <Locale>[
              Locale('en'),
              Locale('zh'),
            ],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: AppTheme.systemOverlay,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const AppRoot(),
          );
        },
      ),
    );
  }
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    if (!controller.initialized) {
      return const _SplashScreen();
    }
    if (!controller.onboardingDone) {
      return const OnboardingFlow();
    }
    if (!controller.hasMediaAccess) {
      return const _AccessGateScreen();
    }
    return const MainShell();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      backgroundColor: AppColors.black,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SweepBoxMark(size: 96),
            const SizedBox(height: 26),
            Text(
              l.tr('appName'),
              style: AppText.headerSmall.copyWith(
                fontSize: 18,
                letterSpacing: 5,
              ),
            ),
            const SizedBox(height: 34),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessGateScreen extends StatefulWidget {
  const _AccessGateScreen();

  @override
  State<_AccessGateScreen> createState() => _AccessGateScreenState();
}

class _AccessGateScreenState extends State<_AccessGateScreen> {
  bool _busy = false;

  Future<void> _requestAccess() async {
    if (_busy) return;
    setState(() => _busy = true);
    final controller = context.app;
    final result = await controller.requestMediaPermission();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.isGranted) {
      final l = context.l;
      await showAppConfirmDialog(
        context,
        title: l.tr('accessTitle'),
        message: l.tr('accessBody'),
        confirmLabel: l.tr('ok'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final controller = context.app;
    return Scaffold(
      backgroundColor: AppColors.black,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 36),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Icon(
                    Icons.photo_library_rounded,
                    size: 40,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  l.tr('accessTitle'),
                  textAlign: TextAlign.center,
                  style: AppText.display.copyWith(fontSize: 28),
                ),
                const SizedBox(height: 14),
                Text(
                  l.tr('accessBody'),
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted.copyWith(fontSize: 14.5, height: 1.5),
                ),
                const SizedBox(height: 30),
                PillButton(
                  label: l.tr('allowAccess'),
                  expand: true,
                  height: 52,
                  busy: _busy,
                  onPressed: _busy ? null : _requestAccess,
                ),
                const SizedBox(height: 12),
                PillButton(
                  label: l.tr('openSettings'),
                  variant: PillVariant.secondary,
                  expand: true,
                  height: 52,
                  onPressed: controller.openSystemSettings,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
