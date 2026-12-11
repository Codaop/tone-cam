import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/shader_service.dart';

class PhotoShaderCanvas extends StatefulWidget {
  const PhotoShaderCanvas({
    super.key,
    required this.image,
    required this.program,
    required this.styleNotifier,
    required this.showOriginalNotifier,
    this.showGridNotifier,
  });

  final ui.Image image;
  final ui.FragmentProgram? program;
  final ValueListenable<StyleParams> styleNotifier;
  final ValueListenable<bool> showOriginalNotifier;
  final ValueListenable<bool>? showGridNotifier;

  @override
  State<PhotoShaderCanvas> createState() => _PhotoShaderCanvasState();
}

class _PhotoShaderCanvasState extends State<PhotoShaderCanvas> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _shader = widget.program?.fragmentShader();
  }

  @override
  void didUpdateWidget(covariant PhotoShaderCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.program != widget.program) {
      _shader?.dispose();
      _shader = widget.program?.fragmentShader();
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PhotoShaderPainter(
        image: widget.image,
        shader: _shader,
        styleNotifier: widget.styleNotifier,
        showOriginalNotifier: widget.showOriginalNotifier,
        showGridNotifier: widget.showGridNotifier,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _PhotoShaderPainter extends CustomPainter {
  _PhotoShaderPainter({
    required this.image,
    required this.shader,
    required this.styleNotifier,
    required this.showOriginalNotifier,
    required this.showGridNotifier,
  }) : super(
          repaint: Listenable.merge(<Listenable>[
            styleNotifier,
            showOriginalNotifier,
            if (showGridNotifier != null) showGridNotifier,
          ]),
        );

  final ui.Image image;
  final ui.FragmentShader? shader;
  final ValueListenable<StyleParams> styleNotifier;
  final ValueListenable<bool> showOriginalNotifier;
  final ValueListenable<bool>? showGridNotifier;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final dstRect = Offset.zero & size;
    final activeShader = shader;

    if (showOriginalNotifier.value || activeShader == null) {
      final srcRect = Rect.fromLTWH(
        0.0,
        0.0,
        image.width.toDouble(),
        image.height.toDouble(),
      );
      canvas.drawImageRect(
        image,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      ShaderService.instance.applyStyleUniforms(
        activeShader,
        styleNotifier.value,
        resolution: size,
        image: image,
      );
      canvas.drawRect(dstRect, Paint()..shader = activeShader);
    }

    if (showGridNotifier?.value == true) {
      final gridPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = 1.0;
      final thirdW = size.width / 3.0;
      final thirdH = size.height / 3.0;

      canvas.drawLine(Offset(thirdW, 0), Offset(thirdW, size.height), gridPaint);
      canvas.drawLine(
        Offset(thirdW * 2, 0),
        Offset(thirdW * 2, size.height),
        gridPaint,
      );
      canvas.drawLine(Offset(0, thirdH), Offset(size.width, thirdH), gridPaint);
      canvas.drawLine(
        Offset(0, thirdH * 2),
        Offset(size.width, thirdH * 2),
        gridPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PhotoShaderPainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.shader != shader;
  }
}
