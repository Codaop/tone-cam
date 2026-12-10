import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/mood_color_matrix.dart';
import 'package:tonecam/services/shader_service.dart';

class CameraViewfinder extends StatefulWidget {
  const CameraViewfinder({
    super.key,
    required this.controller,
    required this.program,
    required this.styleNotifier,
    required this.showGridNotifier,
  });

  final CameraController controller;
  final ui.FragmentProgram? program;
  final ValueListenable<StyleParams> styleNotifier;
  final ValueListenable<bool> showGridNotifier;

  @override
  State<CameraViewfinder> createState() => _CameraViewfinderState();
}

class _CameraViewfinderState extends State<CameraViewfinder> {
  ui.FragmentShader? _activeShader;
  StyleParams? _lastShaderParams;
  ui.FragmentProgram? _lastProgram;

  @override
  void dispose() {
    _activeShader?.dispose();
    super.dispose();
  }

  ui.FragmentShader? _resolveFreshShader(StyleParams params) {
    final program = widget.program;
    if (program == null || !ui.ImageFilter.isShaderFilterSupported) {
      return null;
    }
    if (_activeShader != null &&
        _lastProgram == program &&
        _lastShaderParams == params) {
      return _activeShader;
    }

    final oldShader = _activeShader;
    final nextShader = program.fragmentShader();
    // Hanya set float 2..7 karena ImageFilter.shader mengisi uResolution & uTexture.
    ShaderService.instance.applyStyleUniforms(nextShader, params);

    _activeShader = nextShader;
    _lastShaderParams = params;
    _lastProgram = program;

    if (oldShader != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => oldShader.dispose());
    }
    return nextShader;
  }

  @override
  Widget build(BuildContext context) {
    final previewAspect = widget.controller.value.aspectRatio;
    final portraitRatio =
        previewAspect >= 1.0 ? (1.0 / previewAspect) : previewAspect;

    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = width / (portraitRatio > 0 ? portraitRatio : 0.75);

            final rawPreview = FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: width,
                height: height,
                child: CameraPreview(widget.controller),
              ),
            );

            return ValueListenableBuilder<StyleParams>(
              valueListenable: widget.styleNotifier,
              builder: (context, params, _) {
                final shader = _resolveFreshShader(params);
                if (shader != null) {
                  return ImageFiltered(
                    imageFilter: ui.ImageFilter.shader(shader),
                    child: rawPreview,
                  );
                }
                return ColorFiltered(
                  colorFilter: ColorFilter.matrix(buildMoodColorMatrix(params)),
                  child: rawPreview,
                );
              },
            );
          },
        ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.showGridNotifier,
          builder: (context, showGrid, _) {
            if (!showGrid) return const SizedBox.shrink();
            return IgnorePointer(
              child: CustomPaint(painter: _ViewfinderGridPainter()),
            );
          },
        ),
      ],
    );
  }
}

class _ViewfinderGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;

    final thirdW = size.width / 3.0;
    final thirdH = size.height / 3.0;

    canvas.drawLine(Offset(thirdW, 0), Offset(thirdW, size.height), paint);
    canvas.drawLine(
      Offset(thirdW * 2, 0),
      Offset(thirdW * 2, size.height),
      paint,
    );
    canvas.drawLine(Offset(0, thirdH), Offset(size.width, thirdH), paint);
    canvas.drawLine(
      Offset(0, thirdH * 2),
      Offset(size.width, thirdH * 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ViewfinderGridPainter oldDelegate) => false;
}
