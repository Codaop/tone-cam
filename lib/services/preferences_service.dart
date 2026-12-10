import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/saved_recipe.dart';

class PreferencesService {
  PreferencesService(this._prefs);

  static const String _prefsKey = 'tonecam_prefs_v1';
  static const String _recipesKey = 'tonecam_saved_recipes_v1';
  static const String _capturedPhotosKey = 'tonecam_captured_photos_v1';

  final SharedPreferences _prefs;

  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  AppPreferences loadPreferences() {
    final raw = _prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return const AppPreferences();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppPreferences.fromJson(decoded);
      }
    } catch (_) {
      // Fallback ke default jika payload tersimpan rusak.
    }
    return const AppPreferences();
  }

  Future<void> savePreferences(AppPreferences preferences) async {
    await _prefs.setString(_prefsKey, jsonEncode(preferences.toJson()));
  }

  List<SavedRecipe> loadSavedRecipes() {
    final raw = _prefs.getString(_recipesKey);
    if (raw == null || raw.isEmpty) {
      return <SavedRecipe>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(SavedRecipe.fromJson)
            .toList();
      }
    } catch (_) {
      // Fallback ke daftar kosong jika payload tersimpan rusak.
    }
    return <SavedRecipe>[];
  }

  Future<void> saveRecipes(List<SavedRecipe> recipes) async {
    final encoded = jsonEncode(recipes.map((r) => r.toJson()).toList());
    await _prefs.setString(_recipesKey, encoded);
  }

  List<CapturedPhoto> loadCapturedPhotos() {
    final raw = _prefs.getString(_capturedPhotosKey);
    if (raw == null || raw.isEmpty) {
      return <CapturedPhoto>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(CapturedPhoto.fromJson)
            .toList();
      }
    } catch (_) {
      // Fallback ke daftar kosong jika payload tersimpan rusak.
    }
    return <CapturedPhoto>[];
  }

  Future<void> saveCapturedPhotos(List<CapturedPhoto> photos) async {
    final encoded = jsonEncode(photos.map((p) => p.toJson()).toList());
    await _prefs.setString(_capturedPhotosKey, encoded);
  }
}
