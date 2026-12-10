import 'dart:io' show File;
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/screens/editor_screen.dart';
import 'package:tonecam/services/capture_store_service.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/services/recipe_codec.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/recipe_sheet.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({
    super.key,
    required this.preferencesService,
    required this.captureStoreService,
    required this.currentStyleParams,
    required this.initialSavedRecipes,
  });

  final PreferencesService preferencesService;
  final CaptureStoreService captureStoreService;
  final StyleParams currentStyleParams;
  final List<SavedRecipe> initialSavedRecipes;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final ImagePicker _picker = ImagePicker();

  late List<CapturedPhoto> _photos;
  late List<SavedRecipe> _savedRecipes;
  late StyleParams _currentStyleParams;

  @override
  void initState() {
    super.initState();
    _photos = widget.captureStoreService.loadCapturedPhotos();
    _savedRecipes = List<SavedRecipe>.from(widget.initialSavedRecipes);
    _currentStyleParams = widget.currentStyleParams;
  }

  void _reloadPhotos() {
    setState(() {
      _photos = widget.captureStoreService.loadCapturedPhotos();
    });
  }

  void _openRecipeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ToneCamTheme.surface,
      builder: (context) {
        return RecipeSheet(
          currentParams: _currentStyleParams,
          savedRecipes: _savedRecipes,
          onApplyParams: (params) {
            setState(() => _currentStyleParams = params);
            ScaffoldMessenger.of(this.context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(content: Text('Resep diterapkan ke kamera.')),
              );
          },
          onSaveRecipe: (recipe) {
            _savedRecipes.insert(0, recipe);
            widget.preferencesService.saveRecipes(_savedRecipes);
          },
          onDeleteRecipe: (id) {
            _savedRecipes.removeWhere((item) => item.id == id);
            widget.preferencesService.saveRecipes(_savedRecipes);
          },
        );
      },
    );
  }

  Future<void> _openEditorWithBytes(
    Uint8List bytes,
    StyleParams params,
  ) async {
    final prefs = widget.preferencesService.loadPreferences();
    final updatedParams = await Navigator.of(context).push<StyleParams>(
      MaterialPageRoute<StyleParams>(
        builder: (_) => EditorScreen(
          preferencesService: widget.preferencesService,
          captureStoreService: widget.captureStoreService,
          initialPreferences: prefs.copyWith(lastStyleParams: params),
          initialSavedRecipes: _savedRecipes,
          initialImageBytes: bytes,
          initialStyleParams: params,
          showBackButton: true,
        ),
      ),
    );
    _savedRecipes = widget.preferencesService.loadSavedRecipes();
    _reloadPhotos();
    if (mounted && updatedParams != null) {
      setState(() => _currentStyleParams = updatedParams);
    }
  }

  Future<void> _openCapturedPhoto(CapturedPhoto photo) async {
    final file = File(photo.filePath);
    if (!file.existsSync()) {
      _reloadPhotos();
      return;
    }
    final bytes = await file.readAsBytes();
    final params =
        RecipeCodec.tryDecode(photo.recipeCode) ?? _currentStyleParams;
    if (!mounted) return;
    await _openEditorWithBytes(bytes, params);
  }

  Future<void> _importFromDeviceGallery() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    await _openEditorWithBytes(bytes, _currentStyleParams);
  }

  Future<void> _confirmDelete(CapturedPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ToneCamTheme.surface,
        title: const Text(
          'Hapus Foto?',
          style: TextStyle(color: ToneCamTheme.textPrimary, fontSize: 16),
        ),
        content: const Text(
          'Foto akan dihapus dari daftar ToneCam.',
          style: TextStyle(color: ToneCamTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Batal',
              style: TextStyle(color: ToneCamTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.captureStoreService.deleteCapturedPhoto(photo.id);
      if (mounted) {
        _reloadPhotos();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_currentStyleParams);
        }
      },
      child: Scaffold(
        backgroundColor: ToneCamTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () =>
                          Navigator.of(context).pop(_currentStyleParams),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: ToneCamTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Galeri ToneCam',
                            style: TextStyle(
                              color: ToneCamTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${_photos.length} foto • Album ToneCam',
                            style: const TextStyle(
                              color: ToneCamTheme.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _openRecipeSheet,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: ToneCamTheme.surface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: ToneCamTheme.accent.withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: ToneCamTheme.accent,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Recipe',
                              style: TextStyle(
                                color: ToneCamTheme.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Buka Foto Lain dari Perangkat',
                      onPressed: _importFromDeviceGallery,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: ToneCamTheme.textPrimary,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _photos.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.camera_alt_outlined,
                                size: 44,
                                color: ToneCamTheme.textSecondary
                                    .withValues(alpha: 0.6),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Belum ada foto dari ToneCam',
                                style: TextStyle(
                                  color: ToneCamTheme.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ambil foto dari kamera untuk menyimpannya di album ToneCam.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: ToneCamTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(6),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                        ),
                        itemCount: _photos.length,
                        itemBuilder: (context, index) {
                          final photo = _photos[index];
                          final moodTag = photo.recipeCode.split('|').first;
                          return GestureDetector(
                            onTap: () => _openCapturedPhoto(photo),
                            onLongPress: () => _confirmDelete(photo),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(
                                    File(photo.filePath),
                                    fit: BoxFit.cover,
                                    cacheWidth: 420,
                                  ),
                                  Positioned(
                                    left: 5,
                                    bottom: 5,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.68),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        moodTag,
                                        style: const TextStyle(
                                          color: ToneCamTheme.accent,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
