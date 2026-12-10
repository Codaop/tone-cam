import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart' show Colors, Paint, FilterQuality;
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';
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
  }) async {
    final program = await ShaderService.instance.loadProgram();
    final sourceImage = await ImageLoaderService.decodeExportSource(sourceBytes);

    ui.Image? croppedImage;
    ui.Image? gradedImage;
    ui.Image? composedImage;
    ui.FragmentShader? shader;

    try {
      final layout = options.computeLayout(sourceImage.width, sourceImage.height);
      final targetW = layout.photoTargetWidth;
      final targetH = layout.photoTargetHeight;

      ui.Image shaderInput = sourceImage;
      if (layout.needsPreCrop) {
        croppedImage = await _renderCroppedImage(
          sourceImage,
          layout.srcRect,
          targetW,
          targetH,
        );
        shaderInput = croppedImage;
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

      // Pass 2: Komposisi bingkai putih / Fit framing tanpa mengenai warna shader.
      final ui.Image finalImage;
      if (layout.hasBackground) {
        composedImage = await _composeWithBackground(
          gradedImage,
          layout.outputWidth,
          layout.outputHeight,
          layout.dstRect,
        );
        finalImage = composedImage;
      } else {
        finalImage = gradedImage;
      }

      final byteData = await finalImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Gagal mengonversi hasil render menjadi byte gambar.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final jpegBytes = await FlutterImageCompress.compressWithList(
        pngBytes,
        minWidth: layout.outputWidth,
        minHeight: layout.outputHeight,
        quality: 95,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: false,
        keepExif: false,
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
      croppedImage?.dispose();
      sourceImage.dispose();
    }
  }

  static Future<ExportResult> exportToGallery({
    required Uint8List sourceBytes,
    required StyleParams params,
    required ExportOptions options,
  }) async {
    await _ensureGalleryPermission();

    final rendered = await renderToJpegBytes(
      sourceBytes: sourceBytes,
      params: params,
      options: options,
    );

    await Gal.putImageBytes(rendered.jpegBytes, album: toneCamAlbum);

    return ExportResult(
      width: rendered.width,
      height: rendered.height,
      byteSize: rendered.jpegBytes.length,
      jpegBytes: rendered.jpegBytes,
    );
  }

  static Future<Uint8List> saveCapturedPhotoToGallery({
    required Uint8List rawBytes,
    required StyleParams params,
    required bool applyStyle,
  }) async {
    final Uint8List outputBytes;
    if (applyStyle) {
      final rendered = await renderToJpegBytes(
        sourceBytes: rawBytes,
        params: params,
        options: const ExportOptions(
          resolutionMode: ExportResolutionMode.fullResolution,
        ),
      );
      outputBytes = rendered.jpegBytes;
    } else {
      outputBytes = rawBytes;
    }

    await _ensureGalleryPermission();
    await Gal.putImageBytes(outputBytes, album: toneCamAlbum);
    return outputBytes;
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

  static Future<ui.Image> _renderCroppedImage(
    ui.Image source,
    ui.Rect srcRect,
    int targetW,
    int targetH,
  ) async {
    final recorder = ui.PictureRecorder();
    final dstRect = ui.Rect.fromLTWH(0.0, 0.0, targetW.toDouble(), targetH.toDouble());
    final canvas = ui.Canvas(recorder, dstRect);
    canvas.drawImageRect(
      source,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(targetW, targetH);
    } finally {
      picture.dispose();
    }
  }

  static Future<ui.Image> _composeWithBackground(
    ui.Image photo,
    int outW,
    int outH,
    ui.Rect dstRect,
  ) async {
    final recorder = ui.PictureRecorder();
    final bounds = ui.Rect.fromLTWH(0.0, 0.0, outW.toDouble(), outH.toDouble());
    final canvas = ui.Canvas(recorder, bounds);
    canvas.drawRect(bounds, Paint()..color = Colors.white);
    canvas.drawImageRect(
      photo,
      ui.Rect.fromLTWH(0.0, 0.0, photo.width.toDouble(), photo.height.toDouble()),
      dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(outW, outH);
    } finally {
      picture.dispose();
    }
  }
}
