import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/crop_preset.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/photo_shader_canvas.dart';

class CropEditorScreen extends StatefulWidget {
  const CropEditorScreen({
    super.key,
    required this.image,
    required this.program,
    required this.styleParams,
    required this.flipHorizontal,
    required this.initialPreset,
    required this.initialRect,
    this.initialRotationQuarterTurns = 0,
  });

  final ui.Image image;
  final ui.FragmentProgram? program;
  final StyleParams styleParams;
  final bool flipHorizontal;
  final CropPreset initialPreset;
  final Rect initialRect;
  final int initialRotationQuarterTurns;

  @override
  State<CropEditorScreen> createState() => _CropEditorScreenState();
}

class _CropEditorScreenState extends State<CropEditorScreen> {
  late final ValueNotifier<StyleParams> _styleNotifier;
  final ValueNotifier<bool> _showOriginalNotifier = ValueNotifier<bool>(false);

  late CropPreset _preset;
  late Rect _rect;
  late int _rotationQuarterTurns;
  CropHandle? _activeHandle;
  bool _isDraggingBox = false;

  double get _orientedAspect {
    return _rotationQuarterTurns.isOdd
        ? widget.image.height / widget.image.width
        : widget.image.width / widget.image.height;
  }

  int get _visualRotationTurns {
    return widget.flipHorizontal
        ? normalizeQuarterTurns(-_rotationQuarterTurns)
        : _rotationQuarterTurns;
  }

  @override
  void initState() {
    super.initState();
    _styleNotifier = ValueNotifier<StyleParams>(widget.styleParams);
    _preset = widget.initialPreset;
    _rect = widget.initialRect;
    _rotationQuarterTurns =
        normalizeQuarterTurns(widget.initialRotationQuarterTurns);
  }

  @override
  void dispose() {
    _styleNotifier.dispose();
    _showOriginalNotifier.dispose();
    super.dispose();
  }

  void _selectPreset(CropPreset preset) {
    HapticFeedback.selectionClick();
    setState(() {
      _preset = preset;
      if (preset == CropPreset.original) {
        _rect = kFullCropRect;
      } else if (preset != CropPreset.free) {
        _rect = computeCenteredCropRect(
          imageAspect: _orientedAspect,
          preset: preset,
        );
      }
    });
  }

  void _rotate(int visualDeltaQuarterTurns) {
    HapticFeedback.selectionClick();
    final rawDelta = widget.flipHorizontal
        ? -visualDeltaQuarterTurns
        : visualDeltaQuarterTurns;
    setState(() {
      _rotationQuarterTurns =
          normalizeQuarterTurns(_rotationQuarterTurns + rawDelta);
      if (_preset == CropPreset.original) {
        _rect = kFullCropRect;
      } else if (_preset.aspectRatio != null) {
        _rect = computeCenteredCropRect(
          imageAspect: _orientedAspect,
          preset: _preset,
        );
      } else {
        _rect = rotateNormalizedCropRect(_rect, visualDeltaQuarterTurns);
      }
    });
  }

  void _resetRotation() {
    if (_rotationQuarterTurns == 0) return;
    _rotate(-_visualRotationTurns);
  }

  CropHandle? _hitTestCorner(Offset localPos, Size size) {
    final pxRect = Rect.fromLTRB(
      _rect.left * size.width,
      _rect.top * size.height,
      _rect.right * size.width,
      _rect.bottom * size.height,
    );
    const hitRadius = 30.0;
    final corners = <MapEntry<CropHandle, Offset>>[
      MapEntry(CropHandle.topLeft, pxRect.topLeft),
      MapEntry(CropHandle.topRight, pxRect.topRight),
      MapEntry(CropHandle.bottomLeft, pxRect.bottomLeft),
      MapEntry(CropHandle.bottomRight, pxRect.bottomRight),
    ];

    CropHandle? bestHandle;
    var bestDist = hitRadius;
    for (final entry in corners) {
      final d = (entry.value - localPos).distance;
      if (d <= bestDist) {
        bestDist = d;
        bestHandle = entry.key;
      }
    }
    return bestHandle;
  }

  void _onPanStart(DragStartDetails details, Size size) {
    final handle = _hitTestCorner(details.localPosition, size);
    if (handle != null) {
      HapticFeedback.selectionClick();
      setState(() {
        _activeHandle = handle;
        _isDraggingBox = false;
      });
      return;
    }

    final pxRect = Rect.fromLTRB(
      _rect.left * size.width,
      _rect.top * size.height,
      _rect.right * size.width,
      _rect.bottom * size.height,
    );
    if (pxRect.contains(details.localPosition)) {
      setState(() {
        _activeHandle = null;
        _isDraggingBox = true;
      });
    } else {
      _activeHandle = null;
      _isDraggingBox = false;
    }
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final nd = Offset(
      details.delta.dx / size.width,
      details.delta.dy / size.height,
    );

    if (_activeHandle != null) {
      setState(() {
        if (_preset == CropPreset.original) {
          _preset = CropPreset.free;
        }
        _rect = resizeCropRect(
          current: _rect,
          handle: _activeHandle!,
          normalizedDelta: nd,
          imageAspect: _orientedAspect,
          lockedAspectRatio: _preset.aspectRatio,
        );
      });
    } else if (_isDraggingBox) {
      setState(() {
        _rect = moveCropRect(_rect, nd);
      });
    }
  }

  void _onPanEnd() {
    _activeHandle = null;
    _isDraggingBox = false;
  }

  @override
  Widget build(BuildContext context) {
    final shaderCanvas = PhotoShaderCanvas(
      image: widget.image,
      program: widget.program,
      styleNotifier: _styleNotifier,
      showOriginalNotifier: _showOriginalNotifier,
    );

    Widget orientedCanvas = _rotationQuarterTurns == 0
        ? shaderCanvas
        : RotatedBox(
            quarterTurns: _rotationQuarterTurns,
            child: shaderCanvas,
          );
    if (widget.flipHorizontal) {
      orientedCanvas = Transform.flip(
        flipX: true,
        child: orientedCanvas,
      );
    }

    final angleDeg = _visualRotationTurns * 90;

    return Scaffold(
      backgroundColor: ToneCamTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        color: ToneCamTheme.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Crop',
                        style: TextStyle(
                          color: ToneCamTheme.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      CropResult(
                        preset: _preset,
                        normalizedRect: _rect,
                        rotationQuarterTurns: _rotationQuarterTurns,
                      ),
                    ),
                    child: const Text(
                      'Terapkan',
                      style: TextStyle(
                        color: ToneCamTheme.accent,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _orientedAspect,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (d) => _onPanStart(d, size),
                          onPanUpdate: (d) => _onPanUpdate(d, size),
                          onPanEnd: (_) => _onPanEnd(),
                          onPanCancel: _onPanEnd,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                orientedCanvas,
                                CustomPaint(
                                  painter: _CropOverlayPainter(
                                    normalizedRect: _rect,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RotateIconButton(
                    icon: Icons.rotate_left_rounded,
                    onTap: () => _rotate(-1),
                  ),
                  const SizedBox(width: 14),
                  GestureDetector(
                    onTap: _resetRotation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _rotationQuarterTurns != 0
                            ? ToneCamTheme.accent.withValues(alpha: 0.16)
                            : ToneCamTheme.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _rotationQuarterTurns != 0
                              ? ToneCamTheme.accent.withValues(alpha: 0.65)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        '$angleDeg°',
                        style: ToneCamTheme.tabularNumberStyle.copyWith(
                          fontSize: 12,
                          color: _rotationQuarterTurns != 0
                              ? ToneCamTheme.accent
                              : ToneCamTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  _RotateIconButton(
                    icon: Icons.rotate_right_rounded,
                    onTap: () => _rotate(1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: CropPreset.values.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final preset = CropPreset.values[index];
                  final selected = _preset == preset;
                  return Center(
                    child: GestureDetector(
                      onTap: () => _selectPreset(preset),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? ToneCamTheme.accent
                              : ToneCamTheme.surface.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? ToneCamTheme.accent
                                : Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          preset.label,
                          style: TextStyle(
                            color: selected
                                ? ToneCamTheme.background
                                : ToneCamTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }
}

class _RotateIconButton extends StatelessWidget {
  const _RotateIconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ToneCamTheme.surface.withValues(alpha: 0.8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
        child: Icon(
          icon,
          size: 21,
          color: ToneCamTheme.textPrimary,
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter({required this.normalizedRect});

  final Rect normalizedRect;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Offset.zero & size;
    final cropRect = Rect.fromLTRB(
      normalizedRect.left * size.width,
      normalizedRect.top * size.height,
      normalizedRect.right * size.width,
      normalizedRect.bottom * size.height,
    );

    final maskPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outer)
      ..addRect(cropRect);
    canvas.drawPath(
      maskPath,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..strokeWidth = 0.8;
    final dx = cropRect.width / 3.0;
    final dy = cropRect.height / 3.0;
    for (var i = 1; i <= 2; i++) {
      final x = cropRect.left + dx * i;
      final y = cropRect.top + dy * i;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        gridPaint,
      );
    }

    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final arm = math.min(
      18.0,
      math.min(cropRect.width, cropRect.height) * 0.28,
    );
    final handlePaint = Paint()
      ..color = ToneCamTheme.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawLine(
      cropRect.topLeft,
      cropRect.topLeft + Offset(arm, 0),
      handlePaint,
    );
    canvas.drawLine(
      cropRect.topLeft,
      cropRect.topLeft + Offset(0, arm),
      handlePaint,
    );
    // Top-right
    canvas.drawLine(
      cropRect.topRight,
      cropRect.topRight + Offset(-arm, 0),
      handlePaint,
    );
    canvas.drawLine(
      cropRect.topRight,
      cropRect.topRight + Offset(0, arm),
      handlePaint,
    );
    // Bottom-left
    canvas.drawLine(
      cropRect.bottomLeft,
      cropRect.bottomLeft + Offset(arm, 0),
      handlePaint,
    );
    canvas.drawLine(
      cropRect.bottomLeft,
      cropRect.bottomLeft + Offset(0, -arm),
      handlePaint,
    );
    // Bottom-right
    canvas.drawLine(
      cropRect.bottomRight,
      cropRect.bottomRight + Offset(-arm, 0),
      handlePaint,
    );
    canvas.drawLine(
      cropRect.bottomRight,
      cropRect.bottomRight + Offset(0, -arm),
      handlePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.normalizedRect != normalizedRect;
  }
}
