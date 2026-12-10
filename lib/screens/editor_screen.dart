import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/capture_store_service.dart';
import 'package:tonecam/services/image_export_service.dart';
import 'package:tonecam/services/image_loader_service.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/services/shader_service.dart';
import 'package:tonecam/services/social_share_service.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/export_sheet.dart';
import 'package:tonecam/widgets/grain_mini_slider.dart';
import 'package:tonecam/widgets/mood_selector.dart';
import 'package:tonecam/widgets/palette_slider.dart';
import 'package:tonecam/widgets/photo_shader_canvas.dart';
import 'package:tonecam/widgets/recipe_sheet.dart';
import 'package:tonecam/widgets/tone_color_pad.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.preferencesService,
    required this.initialPreferences,
    required this.initialSavedRecipes,
    this.captureStoreService,
    this.initialImageBytes,
    this.initialStyleParams,
    this.initialFlipHorizontal = false,
    this.showBackButton = false,
  });

  final PreferencesService preferencesService;
  final CaptureStoreService? captureStoreService;
  final AppPreferences initialPreferences;
  final List<SavedRecipe> initialSavedRecipes;
  final Uint8List? initialImageBytes;
  final StyleParams? initialStyleParams;
  final bool initialFlipHorizontal;
  final bool showBackButton;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final ImagePicker _picker = ImagePicker();

  late final ValueNotifier<StyleParams> _styleNotifier;
  final ValueNotifier<bool> _showOriginalNotifier = ValueNotifier<bool>(false);
  late final ValueNotifier<bool> _showGridNotifier;

  late AppPreferences _prefs;
  late List<SavedRecipe> _savedRecipes;
  late bool _isFlippedHorizontal;

  ui.FragmentProgram? _program;
  ui.Image? _previewImage;
  Uint8List? _sourceBytes;
  int? _sourceWidth;
  int? _sourceHeight;

  bool _isLoadingImage = false;
  bool _isPadExpanded = false;
  bool _showGrainSlider = false;

  @override
  void initState() {
    super.initState();
    _prefs = widget.initialPreferences;
    _savedRecipes = List<SavedRecipe>.from(widget.initialSavedRecipes);
    _isFlippedHorizontal = widget.initialFlipHorizontal;
    _styleNotifier = ValueNotifier<StyleParams>(
      widget.initialStyleParams ?? _prefs.lastStyleParams,
    );
    _showGridNotifier = ValueNotifier<bool>(_prefs.showGrid);
    _initShader();
    if (widget.initialImageBytes != null) {
      _loadBytes(widget.initialImageBytes!);
    }
  }

  Future<void> _initShader() async {
    try {
      final program = await ShaderService.instance.loadProgram();
      if (mounted) {
        setState(() => _program = program);
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Gagal memuat shader GPU: $e');
      }
    }
  }

  Future<void> _loadBytes(Uint8List bytes) async {
    setState(() => _isLoadingImage = true);
    try {
      final exportDims = await ImageLoaderService.readExportDimensions(bytes);
      final decoded = await ImageLoaderService.decodePreview(bytes);
      if (!mounted) {
        decoded.dispose();
        return;
      }
      final previous = _previewImage;
      setState(() {
        _previewImage = decoded;
        _sourceBytes = bytes;
        _sourceWidth = exportDims.width.round();
        _sourceHeight = exportDims.height.round();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => previous?.dispose());
    } catch (e) {
      if (mounted) {
        _showMessage('Gagal memuat foto: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingImage = false);
      }
    }
  }

  @override
  void dispose() {
    _previewImage?.dispose();
    _styleNotifier.dispose();
    _showOriginalNotifier.dispose();
    _showGridNotifier.dispose();
    super.dispose();
  }

  Future<void> _persistPreferences() async {
    _prefs = _prefs.copyWith(
      lastStyleParams: _styleNotifier.value,
      showGrid: _showGridNotifier.value,
    );
    await widget.preferencesService.savePreferences(_prefs);
  }

  Future<void> _pickImage() async {
    if (_isLoadingImage) return;
    setState(() => _isLoadingImage = true);

    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final exportDims = await ImageLoaderService.readExportDimensions(bytes);
      final decoded = await ImageLoaderService.decodePreview(bytes);
      if (!mounted) {
        decoded.dispose();
        return;
      }

      final previous = _previewImage;
      setState(() {
        _previewImage = decoded;
        _sourceBytes = bytes;
        _sourceWidth = exportDims.width.round();
        _sourceHeight = exportDims.height.round();
        _isFlippedHorizontal = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => previous?.dispose());
    } catch (e) {
      if (mounted) {
        _showMessage('Gagal memuat foto: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingImage = false);
      }
    }
  }

  void _togglePadExpanded(bool expand) {
    if (_isPadExpanded == expand) return;
    HapticFeedback.lightImpact();
    setState(() => _isPadExpanded = expand);
  }

  void _resetAll() {
    HapticFeedback.selectionClick();
    _styleNotifier.value = StyleParams.defaults;
    _persistPreferences();
  }

  void _toggleGrid() {
    HapticFeedback.selectionClick();
    _showGridNotifier.value = !_showGridNotifier.value;
    _persistPreferences();
  }

  void _toggleSkinGuard() {
    HapticFeedback.selectionClick();
    _styleNotifier.value = _styleNotifier.value.copyWith(
      skinProtect: !_styleNotifier.value.skinProtect,
    );
    _persistPreferences();
  }

  void _toggleGrainSlider() {
    HapticFeedback.selectionClick();
    setState(() => _showGrainSlider = !_showGrainSlider);
  }

  void _toggleFlipHorizontal() {
    HapticFeedback.selectionClick();
    setState(() => _isFlippedHorizontal = !_isFlippedHorizontal);
  }

  void _stepMood(int delta) {
    const moods = ToneMood.values;
    final current = _styleNotifier.value.mood;
    final nextIndex = (current.index + delta + moods.length) % moods.length;
    HapticFeedback.lightImpact();
    _styleNotifier.value = _styleNotifier.value.copyWith(mood: moods[nextIndex]);
    _persistPreferences();
  }

  void _openRecipeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ToneCamTheme.surface,
      builder: (context) {
        return RecipeSheet(
          currentParams: _styleNotifier.value,
          savedRecipes: _savedRecipes,
          onApplyParams: (params) {
            _styleNotifier.value = params;
            _persistPreferences();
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

  void _openExportSheet() {
    final image = _previewImage;
    final bytes = _sourceBytes;
    if (image == null || bytes == null) {
      _showMessage('Pilih foto terlebih dahulu.');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ToneCamTheme.surface,
      builder: (context) {
        return ExportSheet(
          sourceWidth: _sourceWidth ?? image.width,
          sourceHeight: _sourceHeight ?? image.height,
          initialOptions: ExportOptions(
            resolutionMode: _prefs.defaultExportMode,
            watermark: _prefs.enableWatermark,
          ),
          onExport: (options) async {
            _prefs = _prefs.copyWith(
              defaultExportMode: options.resolutionMode,
              enableWatermark: options.watermark,
            );
            await widget.preferencesService.savePreferences(_prefs);
            try {
              final result = await ImageExportService.exportToGallery(
                sourceBytes: bytes,
                params: _styleNotifier.value,
                options: options,
                flipHorizontal: _isFlippedHorizontal,
              );
              if (mounted) {
                _showMessage(
                  'Tersimpan ke Album ToneCam (${result.width}×${result.height} px)',
                );
              }
            } catch (e) {
              if (mounted) {
                _showMessage('Ekspor gagal: $e');
              }
            }
          },
          onShareSocial: (options, platform) async {
            _prefs = _prefs.copyWith(
              defaultExportMode: options.resolutionMode,
              enableWatermark: options.watermark,
            );
            await widget.preferencesService.savePreferences(_prefs);
            try {
              final rendered = await ImageExportService.renderToJpegBytes(
                sourceBytes: bytes,
                params: _styleNotifier.value,
                options: options,
                flipHorizontal: _isFlippedHorizontal,
              );
              final status = await SocialShareService.shareImageBytes(
                jpegBytes: rendered.jpegBytes,
                platform: platform,
              );
              if (mounted && status == 'chooser') {
                _showMessage(
                  '${platform.label} belum terpasang — pilih aplikasi dari menu berbagi.',
                );
              }
            } catch (e) {
              if (mounted) {
                _showMessage('Gagal membagikan ke ${platform.label}: $e');
              }
            }
          },
        );
      },
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.showBackButton,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.showBackButton) {
          Navigator.of(context).pop(_styleNotifier.value);
        }
      },
      child: Scaffold(
        backgroundColor: ToneCamTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 8),
              _buildTopHeader(),
              const SizedBox(height: 10),
              _buildUtilityBar(),
              const SizedBox(height: 8),
              Expanded(child: _buildPhotoArea()),
              if (_showGrainSlider) ...[
                const SizedBox(height: 8),
                GrainMiniSlider(
                  styleNotifier: _styleNotifier,
                  onChangeEnd: _persistPreferences,
                ),
              ],
              const SizedBox(height: 14),
              _buildBottomControlDeck(),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          if (widget.showBackButton)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(_styleNotifier.value),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ToneCamTheme.surface.withValues(alpha: 0.75),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 19,
                  color: ToneCamTheme.textPrimary,
                ),
              ),
            )
          else
            const SizedBox(width: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Center(child: _buildTopParameterPill()),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<StyleParams>(
            valueListenable: _styleNotifier,
            builder: (context, params, _) {
              final showReset = !params.isDefault;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: showReset ? _resetAll : null,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ToneCamTheme.surface.withValues(alpha: 0.75),
                    border: Border.all(
                      color: showReset
                          ? ToneCamTheme.accent.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: showReset
                        ? ToneCamTheme.accent
                        : ToneCamTheme.textSecondary.withValues(alpha: 0.4),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopParameterPill() {
    return ValueListenableBuilder<StyleParams>(
      valueListenable: _styleNotifier,
      builder: (context, params, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: ToneCamTheme.surface.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ParamReadout(label: 'TONE', value: params.tone.round()),
                    const SizedBox(width: 14),
                    _ParamReadout(label: 'COLOR', value: params.color.round()),
                    const SizedBox(width: 14),
                    _ParamReadout(
                      label: 'PALETTE',
                      value: params.palette.round(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUtilityBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: ValueListenableBuilder<StyleParams>(
        valueListenable: _styleNotifier,
        builder: (context, params, _) {
          return ValueListenableBuilder<bool>(
            valueListenable: _showGridNotifier,
            builder: (context, showGrid, _) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _TopIconButton(
                    icon: Icons.grid_3x3_rounded,
                    active: showGrid,
                    onTap: _toggleGrid,
                  ),
                  _TopIconButton(
                    icon: Icons.face_retouching_natural_rounded,
                    active: params.skinProtect,
                    onTap: _toggleSkinGuard,
                  ),
                  _TopIconButton(
                    icon: Icons.grain_rounded,
                    active: _showGrainSlider || params.grain.round() > 0,
                    onTap: _toggleGrainSlider,
                  ),
                  _TopIconButton(
                    icon: Icons.flip_rounded,
                    active: _isFlippedHorizontal,
                    onTap: _toggleFlipHorizontal,
                  ),
                  _TopIconButton(
                    icon: Icons.share_rounded,
                    active: false,
                    onTap: _openRecipeSheet,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPhotoArea() {
    final image = _previewImage;
    if (image == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Container(
          decoration: BoxDecoration(
            color: ToneCamTheme.surface.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Center(
            child: _isLoadingImage
                ? const CircularProgressIndicator(color: ToneCamTheme.accent)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 46,
                        color: ToneCamTheme.textSecondary.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Pilih foto untuk mulai mengatur warna',
                        style: TextStyle(
                          color: ToneCamTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _pickImage,
                        style: FilledButton.styleFrom(
                          backgroundColor: ToneCamTheme.accent,
                          foregroundColor: ToneCamTheme.background,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text(
                          'Pilih Foto dari Galeri',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
    }

    final shaderCanvas = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: PhotoShaderCanvas(
        image: image,
        program: _program,
        styleNotifier: _styleNotifier,
        showOriginalNotifier: _showOriginalNotifier,
        showGridNotifier: _showGridNotifier,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: () {
                  if (_isPadExpanded) {
                    _togglePadExpanded(false);
                  }
                },
                onLongPressStart: (_) => _showOriginalNotifier.value = true,
                onLongPressEnd: (_) => _showOriginalNotifier.value = false,
                onLongPressCancel: () => _showOriginalNotifier.value = false,
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0.0;
                  if (velocity.abs() < 120) return;
                  _stepMood(velocity < 0 ? 1 : -1);
                },
                child: AspectRatio(
                  aspectRatio: image.width / image.height,
                  child: Stack(
                    children: [
                      if (_isFlippedHorizontal)
                        Transform.flip(flipX: true, child: shaderCanvas)
                      else
                        shaderCanvas,
                      ValueListenableBuilder<bool>(
                        valueListenable: _showOriginalNotifier,
                        builder: (context, isOriginal, _) {
                          if (!isOriginal) return const SizedBox.shrink();
                          return Positioned(
                            top: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: const Text(
                                'ORIGINAL',
                                style: TextStyle(
                                  color: ToneCamTheme.textPrimary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<StyleParams>(
            valueListenable: _styleNotifier,
            builder: (context, params, _) {
              return MoodSelector(
                mood: params.mood,
                onMoodChanged: (mood) {
                  _styleNotifier.value = _styleNotifier.value.copyWith(mood: mood);
                  _persistPreferences();
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControlDeck() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: _isPadExpanded
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(width: 48),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ToneColorPad(
                        styleNotifier: _styleNotifier,
                        onChangeEnd: _persistPreferences,
                        onCollapse: () => _togglePadExpanded(false),
                      ),
                      const SizedBox(height: 8),
                      PaletteSlider(
                        styleNotifier: _styleNotifier,
                        onChangeEnd: _persistPreferences,
                      ),
                    ],
                  ),
                  _ShutterExportButton(
                    size: 54,
                    onTap: _openExportSheet,
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(width: 48),
                  _ShutterExportButton(
                    size: 70,
                    onTap: _openExportSheet,
                  ),
                  MiniToneColorPad(
                    styleNotifier: _styleNotifier,
                    onTap: () => _togglePadExpanded(true),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ParamReadout extends StatelessWidget {
  const _ParamReadout({
    required this.label,
    required this.value,
  });

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: ToneCamTheme.labelStyle),
        const SizedBox(width: 5),
        Text('$value', style: ToneCamTheme.tabularNumberStyle),
      ],
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? ToneCamTheme.accent : ToneCamTheme.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ToneCamTheme.surface.withValues(alpha: 0.72),
          border: Border.all(
            color: active
                ? ToneCamTheme.accent.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Icon(icon, size: 21, color: color),
      ),
    );
  }
}

class _ShutterExportButton extends StatelessWidget {
  const _ShutterExportButton({
    required this.size,
    required this.onTap,
  });

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final innerSize = size - 10;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.88),
            width: 2.2,
          ),
        ),
        child: Center(
          child: Container(
            width: innerSize,
            height: innerSize,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Icon(
              Icons.arrow_downward_rounded,
              size: size >= 64 ? 26 : 20,
              color: ToneCamTheme.background,
            ),
          ),
        ),
      ),
    );
  }
}
