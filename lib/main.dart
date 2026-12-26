import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/app_theme.dart';
import 'services/key_value_store.dart';
import 'services/photo_manager_gallery_service.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlay);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  final store = await SharedPreferencesStore.create();
  final controller = AppController(
    gallery: PhotoManagerGalleryService(),
    store: store,
  );
  unawaited(controller.initialize());
  runApp(SweepBoxApp(controller: controller));
}
