import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/screens/editor_screen.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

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
  final initialPrefs = prefsService.loadPreferences();
  final initialRecipes = prefsService.loadSavedRecipes();

  runApp(
    ToneCamApp(
      preferencesService: prefsService,
      initialPreferences: initialPrefs,
      initialSavedRecipes: initialRecipes,
    ),
  );
}

class ToneCamApp extends StatelessWidget {
  const ToneCamApp({
    super.key,
    required this.preferencesService,
    required this.initialPreferences,
    required this.initialSavedRecipes,
  });

  final PreferencesService preferencesService;
  final AppPreferences initialPreferences;
  final List<SavedRecipe> initialSavedRecipes;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ToneCam',
      debugShowCheckedModeBanner: false,
      theme: ToneCamTheme.darkTheme,
      // Fase 1 menggunakan EditorScreen sebagai entry point; Fase 2 beralih ke CameraScreen.
      home: EditorScreen(
        preferencesService: preferencesService,
        initialPreferences: initialPreferences,
        initialSavedRecipes: initialSavedRecipes,
      ),
    );
  }
}
