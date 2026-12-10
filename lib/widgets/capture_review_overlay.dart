import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/mood_color_matrix.dart';
import 'package:tonecam/theme/tonecam_theme.dart';
import 'package:tonecam/widgets/photo_shader_canvas.dart';

class CaptureReviewOverlay extends StatelessWidget {
  const CaptureReviewOverlay({
    super.key,
    required this.rawBytes,
    required this.decodedImage,
    required this.program,
    required this.styleNotifier,
    required this.showGridNotifier,
    required this.applyStyle,
    required this.durationMs,
    required this.onTapEdit,
    this.flipHorizontal = false,
  });

  final Uint8List rawBytes;
  final ui.Image? decodedImage;
  final ui.FragmentProgram? program;
  final ValueListenable<StyleParams> styleNotifier;
  final ValueListenable<bool> showGridNotifier;
  final bool applyStyle;
  final int durationMs;
  final VoidCallback onTapEdit;
  final bool flipHorizontal;

  Widget _buildPhotoLayer() {
    if (applyStyle && decodedImage != null) {
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: decodedImage!.width.toDouble(),
          height: decodedImage!.height.toDouble(),
          child: PhotoShaderCanvas(
            image: decodedImage!,
            program: program,
            styleNotifier: styleNotifier,
            showOriginalNotifier: const _FalseListenable(),
            showGridNotifier: showGridNotifier,
          ),
        ),
      );
    }

    if (applyStyle) {
      return ColorFiltered(
        colorFilter: ColorFilter.matrix(
          buildMoodColorMatrix(styleNotifier.value),
        ),
        child: Image.memory(
          rawBytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    return Image.memory(
      rawBytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final photoLayer = _buildPhotoLayer();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapEdit,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (flipHorizontal)
            Transform.flip(flipX: true, child: photoLayer)
          else
            photoLayer,
          Positioned(
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: ToneCamTheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: ToneCamTheme.accent.withValues(alpha: 0.75),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 13,
                    color: ToneCamTheme.accent,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'EDIT',
                    style: TextStyle(
                      color: ToneCamTheme.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1.0, end: 0.0),
              duration: Duration(milliseconds: durationMs),
              builder: (context, progress, _) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: Container(
                      height: 2.5,
                      color: ToneCamTheme.accent.withValues(alpha: 0.9),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FalseListenable implements ValueListenable<bool> {
  const _FalseListenable();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  bool get value => false;
}
