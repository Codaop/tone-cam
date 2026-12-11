import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/screens/editor_screen.dart';
import 'package:tonecam/services/capture_store_service.dart';
import 'package:tonecam/services/mood_color_matrix.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/services/recipe_codec.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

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

  bool _isSelectionMode = false;
  final Set<String> _selectedIds = <String>{};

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

  void _enterSelectionMode(String photoId) {
    HapticFeedback.mediumImpact();
    setState(() {
      _isSelectionMode = true;
      _selectedIds.add(photoId);
    });
  }

  void _toggleSelection(String photoId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedIds.contains(photoId)) {
        _selectedIds.remove(photoId);
      } else {
        _selectedIds.add(photoId);
      }
    });
  }

  void _exitSelectionMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _selectAllOrClear() {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedIds.length == _photos.length) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(_photos.map((p) => p.id));
      }
    });
  }

  Future<void> _confirmDeleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final count = _selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ToneCamTheme.surface,
        title: Text(
          'Hapus $count Foto?',
          style: const TextStyle(color: ToneCamTheme.textPrimary, fontSize: 16),
        ),
        content: const Text(
          'Foto yang dipilih akan dihapus dari daftar ToneCam.',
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

    if (confirmed != true) return;

    final idsToDelete = List<String>.from(_selectedIds);
    for (final id in idsToDelete) {
      await widget.captureStoreService.deleteCapturedPhoto(id);
    }
    if (!mounted) return;
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
      _photos = widget.captureStoreService.loadCapturedPhotos();
    });
  }

  Future<void> _openEditorWithBytes(
    Uint8List bytes,
    StyleParams params, {
    CapturedPhoto? capturedPhoto,
  }) async {
    final prefs = widget.preferencesService.loadPreferences();
    final updatedParams = await Navigator.of(context).push<StyleParams>(
      MaterialPageRoute<StyleParams>(
        builder: (_) => EditorScreen(
          preferencesService: widget.preferencesService,
          captureStoreService: widget.captureStoreService,
          capturedPhoto: capturedPhoto,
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
    await _openEditorWithBytes(bytes, params, capturedPhoto: photo);
  }

  Future<void> _importFromDeviceGallery() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    await _openEditorWithBytes(bytes, _currentStyleParams);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isSelectionMode) {
          _exitSelectionMode();
        } else {
          Navigator.of(context).pop(_currentStyleParams);
        }
      },
      child: Scaffold(
        backgroundColor: ToneCamTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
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
                                'Ambil foto dari kamera untuk mulai mengedit di ToneCam.',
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
                          final tileParams =
                              RecipeCodec.tryDecode(photo.recipeCode) ??
                                  StyleParams.defaults;
                          final moodTag = photo.recipeCode.split('|').first;
                          final isSelected = _selectedIds.contains(photo.id);

                          return GestureDetector(
                            onTap: () {
                              if (_isSelectionMode) {
                                _toggleSelection(photo.id);
                              } else {
                                _openCapturedPhoto(photo);
                              }
                            },
                            onLongPress: () {
                              if (!_isSelectionMode) {
                                _enterSelectionMode(photo.id);
                              } else {
                                _toggleSelection(photo.id);
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? ToneCamTheme.accent
                                      : Colors.transparent,
                                  width: isSelected ? 2.5 : 0.0,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Transform.flip(
                                      flipX: photo.flipHorizontal,
                                      child: RotatedBox(
                                        quarterTurns: photo.rotationQuarterTurns,
                                        child: ColorFiltered(
                                          colorFilter: ui.ColorFilter.matrix(
                                            buildMoodColorMatrix(tileParams),
                                          ),
                                          child: Image.file(
                                            File(photo.filePath),
                                            fit: BoxFit.cover,
                                            cacheWidth: 420,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      ColoredBox(
                                        color: ToneCamTheme.accent
                                            .withValues(alpha: 0.18),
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
                                          color: Colors.black
                                              .withValues(alpha: 0.68),
                                          borderRadius:
                                              BorderRadius.circular(6),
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
                                    if (_isSelectionMode)
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? ToneCamTheme.accent
                                                : Colors.black
                                                    .withValues(alpha: 0.55),
                                            border: Border.all(
                                              color: isSelected
                                                  ? ToneCamTheme.accent
                                                  : Colors.white
                                                      .withValues(alpha: 0.8),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: isSelected
                                              ? const Icon(
                                                  Icons.check_rounded,
                                                  size: 14,
                                                  color:
                                                      ToneCamTheme.background,
                                                )
                                              : null,
                                        ),
                                      ),
                                  ],
                                ),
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

  Widget _buildHeader() {
    if (_isSelectionMode) {
      final hasSelection = _selectedIds.isNotEmpty;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: SizedBox(
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: _exitSelectionMode,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: ToneCamTheme.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: const Text(
                      'Batal Pilih',
                      style: TextStyle(
                        color: ToneCamTheme.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 96),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${_selectedIds.length} dipilih',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: ToneCamTheme.accent,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Pilih Semua',
                      onPressed: _photos.isEmpty ? null : _selectAllOrClear,
                      icon: Icon(
                        Icons.select_all_rounded,
                        color: _selectedIds.length == _photos.length
                            ? ToneCamTheme.accent
                            : ToneCamTheme.textPrimary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Hapus Terpilih',
                      onPressed: hasSelection ? _confirmDeleteSelected : null,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: hasSelection
                            ? Colors.redAccent
                            : ToneCamTheme.textSecondary.withValues(alpha: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(_currentStyleParams),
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
                  '${_photos.length} foto',
                  style: const TextStyle(
                    color: ToneCamTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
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
    );
  }
}
