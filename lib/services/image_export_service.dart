import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart'
    show
        Color,
        Colors,
        FilterQuality,
        FontWeight,
        Offset,
        Paint,
        Shadow,
        TextDirection,
        TextPainter,
        TextSpan,
        TextStyle;
import 'package:tonecam/models/crop_preset.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/camera_hardware_service.dart';
import 'package:tonecam/services/image_loader_service.dart';
import 'package:tonecam/services/shader_service.dart';

class ExportResult {
  const ExportResult({
    required this.width,
    required this.height,
    required this.byteSize,
    required this.jpegBytes,
  });

  final int width;
  final int height;
  final int byteSize;
  final Uint8List jpegBytes;
}

class RenderedPhotoResult {
  const RenderedPhotoResult({
    required this.jpegBytes,
    required this.width,
    required this.height,
  });

  final Uint8List jpegBytes;
  final int width;
  final int height;
}

class ImageExportService {
  ImageExportService._();

  static const String toneCamAlbum = 'ToneCam';

  static Future<RenderedPhotoResult> renderToJpegBytes({
    required Uint8List sourceBytes,
    required StyleParams params,
    required ExportOptions options,
    bool flipHorizontal = false,
    int rotationQuarterTurns = 0,
  }) async {
    final program = await ShaderService.instance.loadProgram();
    final sourceImage = await ImageLoaderService.decodeExportSource(sourceBytes);

    ui.Image? preparedImage;
    ui.Image? gradedImage;
    ui.Image? composedImage;
    ui.FragmentShader? shader;

    try {
      final turns = normalizeQuarterTurns(rotationQuarterTurns);
      final orientedW = turns.isOdd ? sourceImage.height : sourceImage.width;
      final orientedH = turns.isOdd ? sourceImage.width : sourceImage.height;
      final layout = options.computeLayout(orientedW, orientedH);
      final targetW = layout.photoTargetWidth;
      final targetH = layout.photoTargetHeight;

      ui.Image shaderInput = sourceImage;
      if (layout.needsPreCrop || flipHorizontal || turns != 0) {
        preparedImage = await _renderPreparedImage(
          sourceImage,
          layout.srcRect,
          targetW,
          targetH,
          flipHorizontal: flipHorizontal,
          rotationQuarterTurns: turns,
        );
        shaderInput = preparedImage;
      }

      // Pass 1: Render shader di koordinat (0,0) agar UV foto & grain presisi 100%.
      shader = program.fragmentShader();
      ShaderService.instance.applyStyleUniforms(
        shader,
        params,
        resolution: ui.Size(targetW.toDouble(), targetH.toDouble()),
        image: shaderInput,
      );

      final pass1Recorder = ui.PictureRecorder();
      final pass1Canvas = ui.Canvas(
        pass1Recorder,
        ui.Rect.fromLTWH(0.0, 0.0, targetW.toDouble(), targetH.toDouble()),
      );
      pass1Canvas.drawRect(
        ui.Rect.fromLTWH(0.0, 0.0, targetW.toDouble(), targetH.toDouble()),
        Paint()..shader = shader,
      );
      final pass1Picture = pass1Recorder.endRecording();
      try {
        gradedImage = await pass1Picture.toImage(targetW, targetH);
      } finally {
        pass1Picture.dispose();
      }

      // Pass 2: Komposisi bingkai putih / Fit framing & watermark minimalis tegak.
      final ui.Image finalImage;
      if (layout.hasBackground || options.watermark) {
        composedImage = await _composeOutputImage(
          gradedImage,
          layout: layout,
          whiteBackground: layout.hasBackground,
          watermark: options.watermark,
          whiteBorder: options.whiteBorder,
          moodLabel: params.mood.label,
        );
        finalImage = composedImage;
      } else {
        finalImage = gradedImage;
      }

      final jpegBytes = await _encodeImageToJpeg(
        finalImage,
        layout.outputWidth,
        layout.outputHeight,
      );

      return RenderedPhotoResult(
        jpegBytes: jpegBytes,
        width: layout.outputWidth,
        height: layout.outputHeight,
      );
    } finally {
      shader?.dispose();
      composedImage?.dispose();
      gradedImage?.dispose();
      preparedImage?.dispose();
      sourceImage.dispose();
    }
  }

  static Future<ExportResult> exportToGallery({
    required Uint8List sourceBytes,
    required StyleParams params,
    required ExportOptions options,
    bool flipHorizontal = false,
    int rotationQuarterTurns = 0,
  }) async {
    await _ensureGalleryPermission();
    await CameraHardwareService.startBackgroundExport();
    try {
      final rendered = await renderToJpegBytes(
        sourceBytes: sourceBytes,
        params: params,
        options: options,
        flipHorizontal: flipHorizontal,
        rotationQuarterTurns: rotationQuarterTurns,
      );

      await Gal.putImageBytes(rendered.jpegBytes, album: toneCamAlbum);

      return ExportResult(
        width: rendered.width,
        height: rendered.height,
        byteSize: rendered.jpegBytes.length,
        jpegBytes: rendered.jpegBytes,
      );
    } finally {
      await CameraHardwareService.stopBackgroundExport();
    }
  }

  /// Menyiapkan byte foto bersih untuk penyimpanan internal aplikasi tanpa
  /// mengekspornya ke galeri perangkat.
  static Future<Uint8List> prepareAppCaptureBytes({
    required Uint8List rawBytes,
    required bool flipHorizontal,
  }) async {
    if (!flipHorizontal) {
      return rawBytes;
    }

    final sourceImage = await ImageLoaderService.decodeExportSource(rawBytes);
    ui.Image? flippedImage;
    try {
      flippedImage = await _renderPreparedImage(
        sourceImage,
        ui.Rect.fromLTWH(
          0.0,
          0.0,
          sourceImage.width.toDouble(),
          sourceImage.height.toDouble(),
        ),
        sourceImage.width,
        sourceImage.height,
        flipHorizontal: true,
      );
      return await _encodeImageToJpeg(
        flippedImage,
        sourceImage.width,
        sourceImage.height,
      );
    } finally {
      flippedImage?.dispose();
      sourceImage.dispose();
    }
  }

  static Future<Uint8List> _encodeImageToJpeg(
    ui.Image image,
    int outWidth,
    int outHeight,
  ) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Gagal mengonversi hasil render menjadi byte gambar.');
    }

    final pngBytes = byteData.buffer.asUint8List();
    return FlutterImageCompress.compressWithList(
      pngBytes,
      minWidth: outWidth,
      minHeight: outHeight,
      quality: 95,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: false,
      keepExif: false,
    );
  }

  static Future<void> _ensureGalleryPermission() async {
    final hasAccess = await Gal.hasAccess(toAlbum: true);
    if (!hasAccess) {
      final granted = await Gal.requestAccess(toAlbum: true);
      if (!granted) {
        throw StateError('Izin penyimpanan galeri diperlukan untuk menyimpan foto.');
      }
    }
  }

  static Future<ui.Image> _renderPreparedImage(
    ui.Image source,
    ui.Rect srcRect,
    int targetW,
    int targetH, {
    required bool flipHorizontal,
    int rotationQuarterTurns = 0,
  }) async {
    final turns = normalizeQuarterTurns(rotationQuarterTurns);
    final rawW = source.width.toDouble();
    final rawH = source.height.toDouble();
    final orientedW = turns.isOdd ? rawH : rawW;

    final recorder = ui.PictureRecorder();
    final dstRect =
        ui.Rect.fromLTWH(0.0, 0.0, targetW.toDouble(), targetH.toDouble());
    final canvas = ui.Canvas(recorder, dstRect);

    final scaleX = targetW / math.max(1.0, srcRect.width);
    final scaleY = targetH / math.max(1.0, srcRect.height);

    canvas.scale(scaleX, scaleY);
    canvas.translate(-srcRect.left, -srcRect.top);
    if (flipHorizontal) {
      canvas.translate(orientedW, 0.0);
      canvas.scale(-1.0, 1.0);
    }
    switch (turns) {
      case 1:
        canvas.translate(rawH, 0.0);
        canvas.rotate(math.pi / 2.0);
      case 2:
        canvas.translate(rawW, rawH);
        canvas.rotate(math.pi);
      case 3:
        canvas.translate(0.0, rawW);
        canvas.rotate(-math.pi / 2.0);
      default:
        break;
    }

    canvas.drawImage(
      source,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(targetW, targetH);
    } finally {
      picture.dispose();
    }
  }

  static Future<ui.Image> _composeOutputImage(
    ui.Image photo, {
    required ExportLayout layout,
    required bool whiteBackground,
    required bool watermark,
    required bool whiteBorder,
    required String moodLabel,
  }) async {
    final outW = layout.outputWidth;
    final outH = layout.outputHeight;
    final recorder = ui.PictureRecorder();
    final bounds = ui.Rect.fromLTWH(0.0, 0.0, outW.toDouble(), outH.toDouble());
    final canvas = ui.Canvas(recorder, bounds);

    if (whiteBackground) {
      canvas.drawRect(bounds, Paint()..color = Colors.white);
    }

    canvas.drawImageRect(
      photo,
      ui.Rect.fromLTWH(0.0, 0.0, photo.width.toDouble(), photo.height.toDouble()),
      layout.dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );

    if (watermark) {
      _drawMinimalistWatermark(
        canvas,
        outW: outW,
        outH: outH,
        dstRect: layout.dstRect,
        whiteBorder: whiteBorder,
        moodLabel: moodLabel,
      );
    }

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(outW, outH);
    } finally {
      picture.dispose();
    }
  }

  /// Stempel tipografi tracked-out minimalis ala BeReal/Locket tanpa mengganggu foto.
  static void _drawMinimalistWatermark(
    ui.Canvas canvas, {
    required int outW,
    required int outH,
    required ui.Rect dstRect,
    required bool whiteBorder,
    required String moodLabel,
  }) {
    final minSide = math.min(outW, outH).toDouble();
    final fontSize = (minSide * 0.017).clamp(13.0, 56.0);
    final bottomMarginSpace = outH.toDouble() - dstRect.bottom;
    final onWhiteMargin = whiteBorder && bottomMarginSpace >= fontSize * 1.4;

    final Color textColor = onWhiteMargin
        ? const Color(0xFF1C1C1E).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.84);

    final List<Shadow>? shadows = onWhiteMargin
        ? null
        : <Shadow>[
            Shadow(
              color: Colors.black.withValues(alpha: 0.38),
              blurRadius: fontSize * 0.30,
              offset: Offset(0.0, fontSize * 0.06),
            ),
          ];

    final painter = TextPainter(
      text: TextSpan(
        children: <TextSpan>[
          TextSpan(
            text: 'TONECAM',
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: fontSize * 0.22,
              shadows: shadows,
            ),
          ),
          TextSpan(
            text: ' · $moodLabel',
            style: TextStyle(
              color: textColor.withValues(alpha: onWhiteMargin ? 0.56 : 0.72),
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              letterSpacing: fontSize * 0.14,
              shadows: shadows,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final double x;
    final double y;
    if (onWhiteMargin) {
      x = (outW - painter.width) / 2.0;
      y = dstRect.bottom + (bottomMarginSpace - painter.height) / 2.0;
    } else {
      final inset = (minSide * 0.034).clamp(18.0, 120.0);
      x = inset;
      y = outH - inset - painter.height;
    }

    painter.paint(canvas, Offset(x, y));
  }
}
