import 'dart:async' show Timer, unawaited;
import 'dart:io' show File;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/screens/editor_screen.dart';
import 'package:tonecam/screens/gallery_screen.dart';
import 'package:tonecam/services/camera_hardware_service.dart';
import 'package:tonecam/services/camera_zoom_helper.dart';
import 'package:tonecam/services/capture_store_service.dart';
import 'package:tonecam/services/image_export_service.dart';
import 'package:tonecam/services/image_loader_service.dart';
import 'package:tonecam/services/mood_color_matrix.dart';
import 'package:tonecam/services/preferences_service.dart';
import 'package:tonecam/services/recipe_codec.dart';
import 'package:tonecam/services/shader_service.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/camera_viewfinder.dart';
import 'package:tonecam/widgets/capture_review_overlay.dart';
import 'package:tonecam/widgets/grain_mini_slider.dart';
import 'package:tonecam/widgets/mood_selector.dart';
import 'package:tonecam/widgets/palette_slider.dart';
import 'package:tonecam/widgets/tone_color_pad.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({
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
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  late final ValueNotifier<StyleParams> _styleNotifier;
  late final ValueNotifier<bool> _showGridNotifier;
  late final ValueNotifier<StyleParams> _reviewStyleNotifier;

  late AppPreferences _prefs;
  late List<SavedRecipe> _savedRecipes;
  CapturedPhoto? _latestPhoto;

  ui.FragmentProgram? _program;
  List<CameraDescription> _backCameras = <CameraDescription>[];
  List<CameraDescription> _frontCameras = <CameraDescription>[];
  bool _isFrontCamera = false;
  int _activeBackIndex = 0;
  int _activeFrontIndex = 0;

  CameraController? _controller;
  FlashMode _flashMode = FlashMode.off;

  double _primaryBackMinZoom = 1.0;
  double _primaryBackMaxZoom = 1.0;
  double _primaryFrontMinZoom = 1.0;
  double _primaryFrontMaxZoom = 1.0;
  double _currentMinZoom = 1.0;
  double _currentMaxZoom = 1.0;
  List<ZoomStop> _zoomStops = const <ZoomStop>[
    ZoomStop(label: '1x', zoomLevel: 1.0, isMainLens: true),
  ];
  String _activeZoomLabel = '1x';
  double _currentZoomLevel = 1.0;
  double? _pendingZoomLevel;
  int _mainFocalIndex = 0;

  bool _isInitializingCamera = false;
  bool _isTakingPicture = false;
  bool _showShutterBlink = false;
  bool _showFrontFlashOverlay = false;
  String? _cameraError;

  bool _isPadExpanded = false;
  bool _showGrainSlider = false;
  final GlobalKey _padAreaKey = GlobalKey();
  Offset? _outsideTapStart;

  // Countdown shutter timer state
  Timer? _countdownTimer;
  int _countdownRemaining = 0;

  // Focus & EV state
  Offset? _focusPointNormalized;
  bool _showFocusOverlay = false;
  double _minEv = -2.0;
  double _maxEv = 2.0;
  double _currentEv = 0.0;
  Timer? _focusTimer;

  // Transient status badge (mis. FLASH AUTO, TIMER 3S)
  String? _statusBadge;
  Timer? _statusBadgeTimer;

  // Post-Capture Review state (default 3s)
  Timer? _reviewTimer;
  bool _isReviewing = false;
  bool _reviewFlipHorizontal = false;
  Uint8List? _reviewRawBytes;
  ui.Image? _reviewDecodedImage;
  Future<CapturedPhoto?>? _pendingCaptureSaveFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prefs = widget.initialPreferences;
    _savedRecipes = List<SavedRecipe>.from(widget.initialSavedRecipes);
    _styleNotifier = ValueNotifier<StyleParams>(_prefs.lastStyleParams);
    _showGridNotifier = ValueNotifier<bool>(_prefs.showGrid);
    _reviewStyleNotifier = ValueNotifier<StyleParams>(_prefs.lastStyleParams);

    final stored = widget.captureStoreService.loadCapturedPhotos();
    _latestPhoto = stored.isNotEmpty ? stored.first : null;

    _initShader();
    _initCameraSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(CameraHardwareService.restoreScreenBrightness());
    _reviewTimer?.cancel();
    _countdownTimer?.cancel();
    _focusTimer?.cancel();
    _statusBadgeTimer?.cancel();
    _reviewDecodedImage?.dispose();
    _controller?.dispose();
    _styleNotifier.dispose();
    _showGridNotifier.dispose();
    _reviewStyleNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      unawaited(CameraHardwareService.restoreScreenBrightness());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(CameraHardwareService.restoreScreenBrightness());
      _cancelCountdown();
      _disposeController();
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && !_isInitializingCamera) {
        _initCameraSession();
      }
    }
  }

  Future<void> _initShader() async {
    try {
      final program = await ShaderService.instance.loadProgram();
      if (mounted) {
        setState(() => _program = program);
      }
    } catch (_) {
      // Fallback ke ColorFiltered matriks jika shader gagal dimuat.
    }
  }

  Future<void> _disposeController() async {
    final old = _controller;
    _controller = null;
    if (mounted) {
      setState(() {});
    }
    await old?.dispose();
  }

  Future<CameraController> _createInitializedController(
    CameraDescription description,
  ) async {
    for (final preset in <ResolutionPreset>[
      ResolutionPreset.max,
      ResolutionPreset.veryHigh,
    ]) {
      final candidate = CameraController(
        description,
        preset,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      try {
        await candidate.initialize();
        return candidate;
      } catch (_) {
        await candidate.dispose();
        if (preset == ResolutionPreset.veryHigh) rethrow;
      }
    }
    throw StateError('Gagal menginisialisasi kamera.');
  }

  Future<void> _initCameraSession() async {
    if (_isInitializingCamera) return;
    setState(() {
      _isInitializingCamera = true;
      _cameraError = null;
    });

    try {
      if (_backCameras.isEmpty && _frontCameras.isEmpty) {
        final cameras = await availableCameras();
        _backCameras = cameras
            .where((c) => c.lensDirection == CameraLensDirection.back)
            .toList();
        _frontCameras = cameras
            .where((c) => c.lensDirection == CameraLensDirection.front)
            .toList();

        if (_backCameras.isEmpty && _frontCameras.isEmpty) {
          if (mounted) {
            setState(() => _cameraError = 'Kamera tidak ditemukan pada perangkat.');
          }
          return;
        }
        if (_backCameras.isEmpty) {
          _isFrontCamera = true;
        }
      }

      final CameraDescription description;
      if (_isFrontCamera && _frontCameras.isNotEmpty) {
        if (_activeFrontIndex >= _frontCameras.length) {
          _activeFrontIndex = 0;
        }
        description = _frontCameras[_activeFrontIndex];
      } else {
        if (_activeBackIndex >= _backCameras.length) {
          _activeBackIndex = 0;
        }
        description = _backCameras[_activeBackIndex];
      }

      final nextController = await _createInitializedController(description);

      if (!_isFrontCamera) {
        try {
          await nextController.setFlashMode(_flashMode);
        } catch (_) {
          _flashMode = FlashMode.off;
        }
      }

      var minEv = -2.0;
      var maxEv = 2.0;
      try {
        minEv = await nextController.getMinExposureOffset();
        maxEv = await nextController.getMaxExposureOffset();
      } catch (_) {}

      var minZoom = 1.0;
      var maxZoom = 1.0;
      try {
        minZoom = await nextController.getMinZoomLevel();
        maxZoom = await nextController.getMaxZoomLevel();
      } catch (_) {}

      if (_isFrontCamera && _activeFrontIndex == 0) {
        _primaryFrontMinZoom = minZoom;
        _primaryFrontMaxZoom = maxZoom;
      } else if (!_isFrontCamera && _activeBackIndex == 0) {
        _primaryBackMinZoom = minZoom;
        _primaryBackMaxZoom = maxZoom;
      }

      final stops = buildZoomStops(
        minZoom: _isFrontCamera ? _primaryFrontMinZoom : _primaryBackMinZoom,
        maxZoom: _isFrontCamera ? _primaryFrontMaxZoom : _primaryBackMaxZoom,
        backCameraCount: _backCameras.length,
        frontCameraCount: _frontCameras.length,
        isFrontCamera: _isFrontCamera,
      );

      final desiredZoom =
          (_pendingZoomLevel ?? _currentZoomLevel).clamp(minZoom, maxZoom);
      _pendingZoomLevel = null;
      var appliedZoom = desiredZoom;
      try {
        await nextController.setZoomLevel(desiredZoom);
      } catch (_) {
        appliedZoom = minZoom <= 1.0 && 1.0 <= maxZoom ? 1.0 : minZoom;
      }

      if (!mounted) {
        await nextController.dispose();
        return;
      }

      final old = _controller;
      setState(() {
        _controller = nextController;
        _minEv = minEv;
        _maxEv = maxEv;
        _currentEv = 0.0;
        _currentMinZoom = minZoom;
        _currentMaxZoom = maxZoom;
        _currentZoomLevel = appliedZoom;
        _zoomStops = stops;
        if (!stops.any((s) => s.label == _activeZoomLabel)) {
          _activeZoomLabel = '1x';
          _mainFocalIndex = 0;
        }
        _cameraError = null;
      });
      await old?.dispose();
    } on CameraException catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = e.description ?? 'Izin kamera diperlukan untuk memotret.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _cameraError = 'Gagal membuka kamera: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isInitializingCamera = false);
      }
    }
  }

  Future<void> _persistPreferences() async {
    _prefs = _prefs.copyWith(
      lastStyleParams: _styleNotifier.value,
      showGrid: _showGridNotifier.value,
    );
    await widget.preferencesService.savePreferences(_prefs);
  }

  void _showTransientBadge(String text) {
    _statusBadgeTimer?.cancel();
    setState(() => _statusBadge = text);
    _statusBadgeTimer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) {
        setState(() => _statusBadge = null);
      }
    });
  }

  /// Flip kamera hanya menukar kamera belakang aktif <-> kamera depan.
  Future<void> _flipCamera() async {
    if (_backCameras.isEmpty ||
        _frontCameras.isEmpty ||
        _isInitializingCamera ||
        _isReviewing) {
      return;
    }
    _cancelCountdown();
    HapticFeedback.lightImpact();
    setState(() {
      _isFrontCamera = !_isFrontCamera;
      _activeBackIndex = 0;
      _activeFrontIndex = 0;
      _activeZoomLabel = '1x';
      _currentZoomLevel = 1.0;
      _mainFocalIndex = 0;
      _showFocusOverlay = false;
      if (_isFrontCamera && _flashMode != FlashMode.off) {
        _flashMode = FlashMode.always;
      }
    });
    await _disposeController();
    await _initCameraSession();
  }

  Future<void> _selectZoomStop(ZoomStop stop) async {
    if (_isInitializingCamera || _isReviewing) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    HapticFeedback.selectionClick();
    final targetIndex = stop.physicalBackIndex ?? 0;

    final int nextMainFocalIndex;
    final double targetZoom;
    String? focalBadge;

    if (!_isFrontCamera && stop.isMainLens) {
      final alreadyOnMain =
          _activeZoomLabel == stop.label && _activeBackIndex == targetIndex;
      if (alreadyOnMain && _currentMaxZoom >= 1.5) {
        nextMainFocalIndex = (_mainFocalIndex + 1) % kMainLensFocalSteps.length;
      } else {
        nextMainFocalIndex = 0;
      }
      final focal = kMainLensFocalSteps[nextMainFocalIndex];
      targetZoom = focal.zoomLevel;
      focalBadge =
          '${focal.focalLabel} · ${focal.zoomLevel == 1.0 ? '1x' : '${focal.zoomLevel}x'}';
    } else {
      nextMainFocalIndex = 0;
      targetZoom = stop.zoomLevel;
    }

    if (_isFrontCamera &&
        targetIndex != _activeFrontIndex &&
        targetIndex < _frontCameras.length) {
      setState(() {
        _activeFrontIndex = targetIndex;
        _activeZoomLabel = stop.label;
        _currentZoomLevel = targetZoom;
        _pendingZoomLevel = targetZoom;
        _mainFocalIndex = nextMainFocalIndex;
        _showFocusOverlay = false;
      });
      await _disposeController();
      await _initCameraSession();
      return;
    }

    if (!_isFrontCamera &&
        targetIndex != _activeBackIndex &&
        targetIndex < _backCameras.length) {
      setState(() {
        _activeBackIndex = targetIndex;
        _activeZoomLabel = stop.label;
        _currentZoomLevel = targetZoom;
        _pendingZoomLevel = targetZoom;
        _mainFocalIndex = nextMainFocalIndex;
        _showFocusOverlay = false;
      });
      await _disposeController();
      await _initCameraSession();
      return;
    }

    try {
      final clampedZoom = targetZoom.clamp(_currentMinZoom, _currentMaxZoom);
      await controller.setZoomLevel(clampedZoom);
      setState(() {
        _activeZoomLabel = stop.label;
        _currentZoomLevel = clampedZoom;
        _mainFocalIndex = nextMainFocalIndex;
      });
      if (focalBadge != null) {
        _showTransientBadge(focalBadge);
      }
    } catch (_) {}
  }

  Future<void> _cycleFlashMode() async {
    HapticFeedback.selectionClick();
    if (_isFrontCamera) {
      final nextMode =
          _flashMode == FlashMode.off ? FlashMode.always : FlashMode.off;
      setState(() => _flashMode = nextMode);
      _showTransientBadge(
        nextMode == FlashMode.off ? 'FLASH OFF' : 'SCREEN FLASH ON',
      );
      return;
    }

    final nextMode = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      FlashMode.always => FlashMode.torch,
      _ => FlashMode.off,
    };
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      try {
        await controller.setFlashMode(nextMode);
      } catch (_) {
        _showTransientBadge('FLASH TIDAK TERSEDIA');
        return;
      }
    }
    setState(() => _flashMode = nextMode);
    final label = switch (nextMode) {
      FlashMode.off => 'FLASH OFF',
      FlashMode.auto => 'FLASH AUTO',
      FlashMode.always => 'FLASH ON',
      _ => 'TORCH ON',
    };
    _showTransientBadge(label);
  }

  void _toggleGrid() {
    HapticFeedback.selectionClick();
    _showGridNotifier.value = !_showGridNotifier.value;
    _persistPreferences();
  }

  void _toggleSkinGuard() {
    HapticFeedback.selectionClick();
    final next = !_styleNotifier.value.skinProtect;
    _styleNotifier.value = _styleNotifier.value.copyWith(skinProtect: next);
    _persistPreferences();
    _showTransientBadge(next ? 'SKIN GUARD ON' : 'SKIN GUARD OFF');
  }

  void _toggleGrainSlider() {
    HapticFeedback.selectionClick();
    setState(() => _showGrainSlider = !_showGrainSlider);
  }

  void _cycleShutterTimer() {
    HapticFeedback.selectionClick();
    final nextSec = switch (_prefs.shutterTimerSeconds) {
      0 => 3,
      3 => 10,
      _ => 0,
    };
    setState(() {
      _prefs = _prefs.copyWith(shutterTimerSeconds: nextSec);
    });
    widget.preferencesService.savePreferences(_prefs);
    _showTransientBadge(nextSec == 0 ? 'TIMER OFF' : 'TIMER ${nextSec}S');
  }

  void _togglePadExpanded(bool expand) {
    if (_isPadExpanded == expand) return;
    HapticFeedback.lightImpact();
    setState(() => _isPadExpanded = expand);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_isPadExpanded) {
      _outsideTapStart = null;
      return;
    }
    final box = _padAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      _outsideTapStart = null;
      return;
    }
    final origin = box.localToGlobal(Offset.zero);
    final rect = origin & box.size;
    _outsideTapStart = rect.contains(event.position) ? null : event.position;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final start = _outsideTapStart;
    _outsideTapStart = null;
    if (start == null || !_isPadExpanded) return;
    if ((event.position - start).distance < 18.0) {
      _togglePadExpanded(false);
    }
  }

  void _stepMood(int delta) {
    const moods = ToneMood.values;
    final current = _styleNotifier.value.mood;
    final nextIndex = (current.index + delta + moods.length) % moods.length;
    HapticFeedback.lightImpact();
    _styleNotifier.value = _styleNotifier.value.copyWith(mood: moods[nextIndex]);
    _persistPreferences();
  }

  Future<void> _onTapViewfinder(
    TapUpDetails details,
    BoxConstraints constraints,
  ) async {
    if (_isPadExpanded) {
      _togglePadExpanded(false);
      return;
    }
    if (_isReviewing) return;

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final nx = (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0);
    final ny = (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0);

    _focusTimer?.cancel();
    setState(() {
      _focusPointNormalized = Offset(nx, ny);
      _showFocusOverlay = true;
    });

    try {
      await controller.setFocusPoint(Offset(nx, ny));
      await controller.setExposurePoint(Offset(nx, ny));
    } catch (_) {}

    _scheduleFocusHide();
  }

  void _scheduleFocusHide() {
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) {
        setState(() => _showFocusOverlay = false);
      }
    });
  }

  Future<void> _onExposureChanged(double value) async {
    final controller = _controller;
    setState(() => _currentEv = value);
    _scheduleFocusHide();
    if (controller != null && controller.value.isInitialized) {
      try {
        await controller.setExposureOffset(value);
      } catch (_) {}
    }
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (mounted && _countdownRemaining != 0) {
      setState(() => _countdownRemaining = 0);
    }
  }

  Future<void> _handleShutterPressed() async {
    if (_isReviewing) {
      _dismissReview();
      return;
    }
    if (_countdownRemaining > 0) {
      HapticFeedback.selectionClick();
      _cancelCountdown();
      _showTransientBadge('TIMER DIBATALKAN');
      return;
    }
    if (_isTakingPicture) return;

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final timerSec = _prefs.shutterTimerSeconds;
    if (timerSec > 0) {
      HapticFeedback.selectionClick();
      setState(() => _countdownRemaining = timerSec);
      _countdownTimer?.cancel();
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_countdownRemaining <= 1) {
          timer.cancel();
          _countdownTimer = null;
          setState(() => _countdownRemaining = 0);
          _executeCapture();
        } else {
          HapticFeedback.selectionClick();
          setState(() => _countdownRemaining -= 1);
        }
      });
      return;
    }

    await _executeCapture();
  }

  Future<void> _executeCapture() async {
    if (_isTakingPicture) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() => _isTakingPicture = true);
    HapticFeedback.lightImpact();

    final useFrontScreenFlash = _isFrontCamera && _flashMode != FlashMode.off;

    try {
      if (useFrontScreenFlash) {
        setState(() => _showFrontFlashOverlay = true);
        await CameraHardwareService.setScreenBrightness(1.0);
        await Future<void>.delayed(const Duration(milliseconds: 220));
      }

      // Biarkan flash & capture berjalan sinkron di CameraX, baru picu blink & suara shutter.
      final xFile = await controller.takePicture();

      if (useFrontScreenFlash) {
        if (mounted) {
          setState(() => _showFrontFlashOverlay = false);
        }
        unawaited(CameraHardwareService.restoreScreenBrightness());
      }

      if (mounted) {
        HapticFeedback.mediumImpact();
        unawaited(CameraHardwareService.playShutterSound());
        setState(() => _showShutterBlink = true);
        Timer(const Duration(milliseconds: 80), () {
          if (mounted) {
            setState(() => _showShutterBlink = false);
          }
        });
      }

      final Uint8List rawBytes;
      try {
        rawBytes = await xFile.readAsBytes();
      } finally {
        try {
          final tempFile = File(xFile.path);
          if (tempFile.existsSync()) {
            await tempFile.delete();
          }
        } catch (_) {}
      }

      if (!mounted) return;

      final styleSnapshot = _styleNotifier.value;
      final isFrontCapture = _isFrontCamera;
      final reviewMs = _prefs.reviewDurationMs > 0 ? _prefs.reviewDurationMs : 3000;

      _startReviewOverlay(
        rawBytes: rawBytes,
        params: styleSnapshot,
        durationMs: reviewMs,
        flipHorizontal: isFrontCapture,
      );

      final saveFuture = _saveCapturedPhotoInBackground(
        rawBytes,
        styleSnapshot,
        flipHorizontal: isFrontCapture,
      );
      _pendingCaptureSaveFuture = saveFuture;
      unawaited(
        saveFuture.whenComplete(() {
          if (identical(_pendingCaptureSaveFuture, saveFuture)) {
            _pendingCaptureSaveFuture = null;
          }
        }),
      );
    } catch (_) {
      if (mounted) {
        _showTransientBadge('GAGAL MEMOTRET');
      }
    } finally {
      if (useFrontScreenFlash) {
        unawaited(CameraHardwareService.restoreScreenBrightness());
        if (mounted && _showFrontFlashOverlay) {
          setState(() => _showFrontFlashOverlay = false);
        }
      }
      if (mounted) {
        setState(() => _isTakingPicture = false);
      }
    }
  }

  void _startReviewOverlay({
    required Uint8List rawBytes,
    required StyleParams params,
    required int durationMs,
    required bool flipHorizontal,
  }) {
    _reviewTimer?.cancel();
    final oldDecoded = _reviewDecodedImage;
    _reviewStyleNotifier.value = params;
    setState(() {
      _isReviewing = true;
      _reviewFlipHorizontal = flipHorizontal;
      _reviewRawBytes = rawBytes;
      _reviewDecodedImage = null;
      _showFocusOverlay = false;
    });
    if (oldDecoded != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => oldDecoded.dispose());
    }

    ImageLoaderService.decodePreview(rawBytes).then((decoded) {
      if (!mounted || !_isReviewing || _reviewRawBytes != rawBytes) {
        decoded.dispose();
        return;
      }
      setState(() => _reviewDecodedImage = decoded);
    }).catchError((_) {});

    _reviewTimer = Timer(Duration(milliseconds: durationMs), _dismissReview);
  }

  void _dismissReview() {
    _reviewTimer?.cancel();
    final oldDecoded = _reviewDecodedImage;
    if (!mounted) {
      oldDecoded?.dispose();
      return;
    }
    setState(() {
      _isReviewing = false;
      _reviewFlipHorizontal = false;
      _reviewRawBytes = null;
      _reviewDecodedImage = null;
    });
    if (oldDecoded != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => oldDecoded.dispose());
    }
  }

  Future<CapturedPhoto?> _saveCapturedPhotoInBackground(
    Uint8List rawBytes,
    StyleParams params, {
    required bool flipHorizontal,
  }) async {
    try {
      final appBytes = await ImageExportService.prepareAppCaptureBytes(
        rawBytes: rawBytes,
        flipHorizontal: flipHorizontal,
      );
      final entry = await widget.captureStoreService.saveCapturedBytes(
        appBytes,
        RecipeCodec.encode(params),
      );
      if (mounted) {
        setState(() => _latestPhoto = entry);
      }
      return entry;
    } catch (_) {
      if (mounted) {
        _showTransientBadge('GAGAL MENYIMPAN FOTO');
      }
      return null;
    }
  }

  Future<void> _openEditorWithBytes(
    Uint8List bytes,
    StyleParams params, {
    bool flipHorizontal = false,
  }) async {
    final pendingSave = _pendingCaptureSaveFuture;
    _dismissReview();

    Uint8List effectiveBytes = bytes;
    bool effectiveFlip = flipHorizontal;
    CapturedPhoto? savedPhoto;

    if (pendingSave != null) {
      savedPhoto = await pendingSave;
      if (savedPhoto != null) {
        final file = File(savedPhoto.filePath);
        if (file.existsSync()) {
          effectiveBytes = await file.readAsBytes();
          effectiveFlip = savedPhoto.flipHorizontal;
        }
      }
    }
    if (!mounted) return;

    final updatedParams = await Navigator.of(context).push<StyleParams>(
      MaterialPageRoute<StyleParams>(
        builder: (_) => EditorScreen(
          preferencesService: widget.preferencesService,
          captureStoreService: widget.captureStoreService,
          capturedPhoto: savedPhoto,
          initialPreferences: _prefs.copyWith(lastStyleParams: params),
          initialSavedRecipes: _savedRecipes,
          initialImageBytes: effectiveBytes,
          initialStyleParams: params,
          initialFlipHorizontal: effectiveFlip,
          showBackButton: true,
        ),
      ),
    );
    _savedRecipes = widget.preferencesService.loadSavedRecipes();
    final stored = widget.captureStoreService.loadCapturedPhotos();
    if (mounted) {
      setState(() {
        _latestPhoto = stored.isNotEmpty ? stored.first : null;
      });
      if (updatedParams != null) {
        _styleNotifier.value = updatedParams;
        _persistPreferences();
      }
    }
  }

  Future<void> _openGalleryScreen() async {
    _dismissReview();
    _cancelCountdown();
    final updatedParams = await Navigator.of(context).push<StyleParams>(
      MaterialPageRoute<StyleParams>(
        builder: (_) => GalleryScreen(
          preferencesService: widget.preferencesService,
          captureStoreService: widget.captureStoreService,
          currentStyleParams: _styleNotifier.value,
          initialSavedRecipes: _savedRecipes,
        ),
      ),
    );
    _savedRecipes = widget.preferencesService.loadSavedRecipes();
    final stored = widget.captureStoreService.loadCapturedPhotos();
    if (mounted) {
      setState(() {
        _latestPhoto = stored.isNotEmpty ? stored.first : null;
      });
      if (updatedParams != null) {
        _styleNotifier.value = updatedParams;
        _persistPreferences();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shouldInterceptBack =
        _isReviewing || _countdownRemaining > 0 || _isPadExpanded;
    return PopScope(
      canPop: !shouldInterceptBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isReviewing) {
          _dismissReview();
        } else if (_countdownRemaining > 0) {
          _cancelCountdown();
        } else if (_isPadExpanded) {
          _togglePadExpanded(false);
        }
      },
      child: Scaffold(
        backgroundColor: ToneCamTheme.background,
        body: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _handlePointerDown,
          onPointerUp: _handlePointerUp,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    _buildTopHeader(),
                    const SizedBox(height: 10),
                    _buildIconUtilityBar(),
                    const SizedBox(height: 8),
                    Expanded(child: _buildViewfinderSection()),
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
              if (_showFrontFlashOverlay)
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFFFFFDF8)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Center(
        child: Text(
          'ToneCam',
          style: TextStyle(
            color: ToneCamTheme.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w500,
            letterSpacing: 2.2,
          ),
        ),
      ),
    );
  }

  Widget _buildIconUtilityBar() {
    final flashIcon = switch (_flashMode) {
      FlashMode.auto => Icons.flash_auto_rounded,
      FlashMode.always => Icons.flash_on_rounded,
      FlashMode.torch => Icons.flashlight_on_rounded,
      _ => Icons.flash_off_rounded,
    };

    final timerIcon = switch (_prefs.shutterTimerSeconds) {
      3 => Icons.timer_3_outlined,
      10 => Icons.timer_10_outlined,
      _ => Icons.timer_off_outlined,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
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
                    icon: flashIcon,
                    active: _flashMode != FlashMode.off,
                    onTap: _cycleFlashMode,
                  ),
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
                    icon: timerIcon,
                    active: _prefs.shutterTimerSeconds > 0,
                    onTap: _cycleShutterTimer,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildViewfinderSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    color: ToneCamTheme.surface.withValues(alpha: 0.35),
                    child: _buildViewfinderContent(),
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

  Widget _buildViewfinderContent() {
    if (_cameraError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                size: 40,
                color: ToneCamTheme.textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                _cameraError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ToneCamTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _initCameraSession,
                style: FilledButton.styleFrom(
                  backgroundColor: ToneCamTheme.accent,
                  foregroundColor: ToneCamTheme.background,
                ),
                child: const Text(
                  'Coba Lagi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: ToneCamTheme.accent),
      );
    }

    final canFlip = _backCameras.isNotEmpty && _frontCameras.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) => _onTapViewfinder(details, constraints),
              onHorizontalDragEnd: (details) {
                if (_isReviewing) return;
                final velocity = details.primaryVelocity ?? 0.0;
                if (velocity.abs() < 120) return;
                _stepMood(velocity < 0 ? 1 : -1);
              },
              child: CameraViewfinder(
                controller: controller,
                program: _program,
                styleNotifier: _styleNotifier,
                showGridNotifier: _showGridNotifier,
              ),
            ),
            if (_showFocusOverlay &&
                _focusPointNormalized != null &&
                !_isReviewing) ...[
              Positioned(
                left: (_focusPointNormalized!.dx * constraints.maxWidth) - 24,
                top: (_focusPointNormalized!.dy * constraints.maxHeight) - 24,
                child: IgnorePointer(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: ToneCamTheme.accent,
                        width: 1.6,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              if (_maxEv > _minEv)
                Positioned(
                  right: 12,
                  top: 32,
                  bottom: 64,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 148,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: ToneCamTheme.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2.5,
                            activeTrackColor: ToneCamTheme.accent,
                            inactiveTrackColor:
                                Colors.white.withValues(alpha: 0.25),
                            thumbColor: ToneCamTheme.accent,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12,
                            ),
                          ),
                          child: Slider(
                            value: _currentEv.clamp(_minEv, _maxEv),
                            min: _minEv,
                            max: _maxEv,
                            onChanged: _onExposureChanged,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            if (_statusBadge != null)
              Positioned(
                top: 10,
                left: 10,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Text(
                      _statusBadge!,
                      style: const TextStyle(
                        color: ToneCamTheme.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ),
            if (_countdownRemaining > 0)
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 86,
                    height: 86,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.52),
                      border: Border.all(
                        color: ToneCamTheme.accent.withValues(alpha: 0.8),
                        width: 2,
                      ),
                    ),
                    child: Text(
                      '$_countdownRemaining',
                      style: const TextStyle(
                        color: ToneCamTheme.textPrimary,
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            if (!_isReviewing &&
                _countdownRemaining == 0 &&
                (_zoomStops.length > 1 ||
                    (!_isFrontCamera && _currentMaxZoom >= 1.5)))
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ToneCamTheme.surface.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final stop in _zoomStops)
                          GestureDetector(
                            onTap: () => _selectZoomStop(stop),
                            child: Builder(
                              builder: (context) {
                                final isSelected = _activeZoomLabel == stop.label;
                                final displayLabel = (!_isFrontCamera &&
                                        stop.isMainLens &&
                                        isSelected)
                                    ? kMainLensFocalSteps[_mainFocalIndex]
                                        .pillLabel
                                    : stop.label;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.rectangle,
                                    borderRadius: BorderRadius.circular(999),
                                    color: isSelected
                                        ? ToneCamTheme.accent
                                        : Colors.transparent,
                                  ),
                                  child: Text(
                                    displayLabel,
                                    style: TextStyle(
                                      color: isSelected
                                          ? ToneCamTheme.background
                                          : ToneCamTheme.textPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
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
              ),
            if (!_isReviewing && canFlip)
              Positioned(
                right: 12,
                bottom: 12,
                child: GestureDetector(
                  onTap: _flipCamera,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ToneCamTheme.surface.withValues(alpha: 0.55),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: const Icon(
                      Icons.cameraswitch_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (_isReviewing && _reviewRawBytes != null)
              CaptureReviewOverlay(
                rawBytes: _reviewRawBytes!,
                decodedImage: _reviewDecodedImage,
                program: _program,
                styleNotifier: _reviewStyleNotifier,
                showGridNotifier: _showGridNotifier,
                applyStyle: true,
                flipHorizontal: _reviewFlipHorizontal,
                durationMs: _prefs.reviewDurationMs > 0
                    ? _prefs.reviewDurationMs
                    : 3000,
                onTapEdit: () {
                  final bytes = _reviewRawBytes;
                  if (bytes == null) return;
                  _openEditorWithBytes(
                    bytes,
                    _reviewStyleNotifier.value,
                    flipHorizontal: _reviewFlipHorizontal,
                  );
                },
              ),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showShutterBlink ? 0.88 : 0.0,
                duration: const Duration(milliseconds: 80),
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ],
        );
      },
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
                  _LatestThumbnailButton(
                    latestPhoto: _latestPhoto,
                    onTap: _openGalleryScreen,
                  ),
                  Column(
                    key: _padAreaKey,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ToneColorPad(
                        styleNotifier: _styleNotifier,
                        onChangeEnd: _persistPreferences,
                      ),
                      const SizedBox(height: 8),
                      PaletteSlider(
                        styleNotifier: _styleNotifier,
                        onChangeEnd: _persistPreferences,
                      ),
                    ],
                  ),
                  _CameraShutterButton(
                    size: 54,
                    isBusy: _isTakingPicture,
                    isCountingDown: _countdownRemaining > 0,
                    onTap: _handleShutterPressed,
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _LatestThumbnailButton(
                    latestPhoto: _latestPhoto,
                    onTap: _openGalleryScreen,
                  ),
                  _CameraShutterButton(
                    size: 70,
                    isBusy: _isTakingPicture,
                    isCountingDown: _countdownRemaining > 0,
                    onTap: _handleShutterPressed,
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
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ToneCamTheme.surface.withValues(alpha: 0.72),
          border: Border.all(
            color: active
                ? ToneCamTheme.accent.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Icon(icon, size: 23, color: color),
      ),
    );
  }
}

class _LatestThumbnailButton extends StatelessWidget {
  const _LatestThumbnailButton({
    required this.latestPhoto,
    required this.onTap,
  });

  final CapturedPhoto? latestPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = latestPhoto;
    final hasFile = photo != null && File(photo.filePath).existsSync();
    final thumbParams = photo != null
        ? (RecipeCodec.tryDecode(photo.recipeCode) ?? StyleParams.defaults)
        : StyleParams.defaults;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: ToneCamTheme.surface.withValues(alpha: 0.8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: hasFile
            ? Transform.flip(
                flipX: photo.flipHorizontal,
                child: RotatedBox(
                  quarterTurns: photo.rotationQuarterTurns,
                  child: ColorFiltered(
                    colorFilter: ui.ColorFilter.matrix(
                      buildMoodColorMatrix(thumbParams),
                    ),
                    child: Image.file(
                      File(photo.filePath),
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                    ),
                  ),
                ),
              )
            : const Icon(
                Icons.photo_library_outlined,
                size: 21,
                color: ToneCamTheme.textPrimary,
              ),
      ),
    );
  }
}

class _CameraShutterButton extends StatelessWidget {
  const _CameraShutterButton({
    required this.size,
    required this.isBusy,
    required this.isCountingDown,
    required this.onTap,
  });

  final double size;
  final bool isBusy;
  final bool isCountingDown;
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
            color: (isBusy || isCountingDown)
                ? ToneCamTheme.accent
                : Colors.white.withValues(alpha: 0.92),
            width: 2.5,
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
            child: isCountingDown
                ? Icon(
                    Icons.stop_rounded,
                    size: size >= 64 ? 26 : 20,
                    color: ToneCamTheme.background,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
