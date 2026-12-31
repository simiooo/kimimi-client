import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';

import 'package:kimi_client/app/services/app_services.dart';
import 'package:kimi_client/app/shell/app_root.dart';
import 'package:kimi_client/core/db/database.dart';

export 'app/shell/app_root.dart' show KimimiApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDatabase.openDefault();
  final services = AppServices.create(db: db);
  var onboardingCompleted = false;
  try {
    onboardingCompleted = await services.onboardingPrefs.isCompleted().timeout(
      const Duration(seconds: 2),
    );
  } catch (_) {
    onboardingCompleted = false;
  }
  SystemChrome.setSystemUIOverlayStyle(
    kimiSystemOverlayStyle(Brightness.light),
  );
  runApp(
    KimimiApp(services: services, onboardingCompleted: onboardingCompleted),
  );
}
