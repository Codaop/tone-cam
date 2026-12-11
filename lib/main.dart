import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/screens/camera_screen.dart';
import 'package:tonecam/services/capture_store_service.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/splash_loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ToneCamTheme.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final prefsService = await PreferencesService.create();
  final captureStoreService = CaptureStoreService(prefsService);
  final initialPrefs = prefsService.loadPreferences();
  final initialRecipes = prefsService.loadSavedRecipes();

  runApp(
    ToneCamApp(
      preferencesService: prefsService,
      captureStoreService: captureStoreService,
      initialPreferences: initialPrefs,
      initialSavedRecipes: initialRecipes,
    ),
  );
}

class ToneCamApp extends StatelessWidget {
  const ToneCamApp({
    super.key,
    required this.preferencesService,
    required this.captureStoreService,
    required this.initialPreferences,
    required this.initialSavedRecipes,
  });

  final PreferencesService preferencesService;
  final CaptureStoreService captureStoreService;
  final AppPreferences initialPreferences;
  final List<SavedRecipe> initialSavedRecipes;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ToneCam',
      debugShowCheckedModeBanner: false,
      theme: ToneCamTheme.darkTheme,
      home: SplashGate(
        child: CameraScreen(
          preferencesService: preferencesService,
          captureStoreService: captureStoreService,
          initialPreferences: initialPreferences,
          initialSavedRecipes: initialSavedRecipes,
        ),
      ),
    );
  }
}
