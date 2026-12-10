import 'dart:math' as math;
import 'dart:ui' show Rect;
import 'package:flutter/foundation.dart';

enum ExportResolutionMode {
  socialSharp('Social Sharp', '1080px Anti-Kompresi'),
  fullResolution('Full Resolution', 'Resolusi Asli (Max 4096px)');

  const ExportResolutionMode(this.title, this.subtitle);

  final String title;
  final String subtitle;

  static ExportResolutionMode fromName(String? raw) {
    for (final mode in ExportResolutionMode.values) {
      if (mode.name == raw) return mode;
    }
    return ExportResolutionMode.socialSharp;
  }
}

enum ExportAspectRatio {
  original('Original'),
  fourFive('4:5'),
  nineSixteen('9:16');

  const ExportAspectRatio(this.label);

  final String label;

  double? get numericRatio {
    return switch (this) {
      ExportAspectRatio.original => null,
      ExportAspectRatio.fourFive => 4.0 / 5.0,
      ExportAspectRatio.nineSixteen => 9.0 / 16.0,
    };
  }
}

enum ExportFitMode {
  fit('Fit (Utuh)'),
  crop('Crop (Penuh)');

  const ExportFitMode(this.label);

  final String label;
}

@immutable
class ExportLayout {
  const ExportLayout({
    required this.outputWidth,
    required this.outputHeight,
    required this.photoTargetWidth,
    required this.photoTargetHeight,
    required this.srcRect,
    required this.dstRect,
    required this.hasBackground,
    required this.needsPreCrop,
  });

  final int outputWidth;
  final int outputHeight;
  final int photoTargetWidth;
  final int photoTargetHeight;
  final Rect srcRect;
  final Rect dstRect;
  final bool hasBackground;
  final bool needsPreCrop;
}

@immutable
class ExportOptions {
  const ExportOptions({
    this.resolutionMode = ExportResolutionMode.socialSharp,
    this.aspectRatio = ExportAspectRatio.original,
    this.fitMode = ExportFitMode.fit,
    this.whiteBorder = false,
    this.watermark = true,
  });

  static const int maxGpuDimension = 4096;
  static const int socialWidth = 1080;
  static const double borderRatio = 0.06;

  final ExportResolutionMode resolutionMode;
  final ExportAspectRatio aspectRatio;
  final ExportFitMode fitMode;
  final bool whiteBorder;
  final bool watermark;

  ExportOptions copyWith({
    ExportResolutionMode? resolutionMode,
    ExportAspectRatio? aspectRatio,
    ExportFitMode? fitMode,
    bool? whiteBorder,
    bool? watermark,
  }) {
    return ExportOptions(
      resolutionMode: resolutionMode ?? this.resolutionMode,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      fitMode: fitMode ?? this.fitMode,
      whiteBorder: whiteBorder ?? this.whiteBorder,
      watermark: watermark ?? this.watermark,
    );
  }

  ExportLayout computeLayout(int srcWidth, int srcHeight) {
    assert(srcWidth > 0 && srcHeight > 0);
    final srcW = srcWidth.toDouble();
    final srcH = srcHeight.toDouble();
    final srcAspect = srcW / srcH;

    final int outW;
    final int outH;

    if (resolutionMode == ExportResolutionMode.socialSharp) {
      switch (aspectRatio) {
        case ExportAspectRatio.original:
          outW = socialWidth;
          outH = (socialWidth / srcAspect).round().clamp(1, maxGpuDimension);
        case ExportAspectRatio.fourFive:
          outW = socialWidth;
          outH = 1350;
        case ExportAspectRatio.nineSixteen:
          outW = socialWidth;
          outH = 1920;
      }
    } else {
      final targetAspect = aspectRatio.numericRatio ?? srcAspect;
      if (aspectRatio == ExportAspectRatio.original) {
        final maxSide = math.max(srcWidth, srcHeight);
        if (maxSide <= maxGpuDimension) {
          outW = srcWidth;
          outH = srcHeight;
        } else {
          final scale = maxGpuDimension / maxSide;
          outW = (srcW * scale).round().clamp(1, maxGpuDimension);
          outH = (srcH * scale).round().clamp(1, maxGpuDimension);
        }
      } else if (fitMode == ExportFitMode.fit) {
        if (srcAspect > targetAspect) {
          final w = math.min(srcWidth, maxGpuDimension);
          final h = (w / targetAspect).round();
          if (h <= maxGpuDimension) {
            outW = w;
            outH = h;
          } else {
            outH = maxGpuDimension;
            outW = (maxGpuDimension * targetAspect).round().clamp(1, maxGpuDimension);
          }
        } else {
          final h = math.min(srcHeight, maxGpuDimension);
          final w = (h * targetAspect).round();
          if (w <= maxGpuDimension) {
            outW = w;
            outH = h;
          } else {
            outW = maxGpuDimension;
            outH = (maxGpuDimension / targetAspect).round().clamp(1, maxGpuDimension);
          }
        }
      } else {
        // Crop mode: ambil dimensi terbesar berdasar targetAspect tanpa melebihi batas GPU.
        if (srcAspect > targetAspect) {
          final h = math.min(srcHeight, maxGpuDimension);
          final w = (h * targetAspect).round().clamp(1, maxGpuDimension);
          outW = w;
          outH = h;
        } else {
          final w = math.min(srcWidth, maxGpuDimension);
          final h = (w / targetAspect).round().clamp(1, maxGpuDimension);
          outW = w;
          outH = h;
        }
      }
    }

    final borderPx = whiteBorder
        ? (math.min(outW, outH) * borderRatio).roundToDouble()
        : 0.0;
    final innerRect = Rect.fromLTWH(
      borderPx,
      borderPx,
      math.max(1.0, outW - borderPx * 2.0),
      math.max(1.0, outH - borderPx * 2.0),
    );

    final bool isCrop =
        aspectRatio != ExportAspectRatio.original && fitMode == ExportFitMode.crop;

    final Rect srcRect;
    final Rect dstRect;

    if (!isCrop) {
      srcRect = Rect.fromLTWH(0.0, 0.0, srcW, srcH);
      final scale = math.min(innerRect.width / srcW, innerRect.height / srcH);
      final dstW = srcW * scale;
      final dstH = srcH * scale;
      final dstX = innerRect.left + (innerRect.width - dstW) / 2.0;
      final dstY = innerRect.top + (innerRect.height - dstH) / 2.0;
      dstRect = Rect.fromLTWH(dstX, dstY, dstW, dstH);
    } else {
      dstRect = innerRect;
      final innerAspect = innerRect.width / innerRect.height;
      if (srcAspect > innerAspect) {
        final cropW = srcH * innerAspect;
        final cropX = (srcW - cropW) / 2.0;
        srcRect = Rect.fromLTWH(cropX, 0.0, cropW, srcH);
      } else {
        final cropH = srcW / innerAspect;
        final cropY = (srcH - cropH) / 2.0;
        srcRect = Rect.fromLTWH(0.0, cropY, srcW, cropH);
      }
    }

    final photoW = dstRect.width.round().clamp(1, maxGpuDimension);
    final photoH = dstRect.height.round().clamp(1, maxGpuDimension);
    final hasBg = whiteBorder ||
        dstRect.left.round() != 0 ||
        dstRect.top.round() != 0 ||
        photoW != outW ||
        photoH != outH;

    return ExportLayout(
      outputWidth: outW,
      outputHeight: outH,
      photoTargetWidth: photoW,
      photoTargetHeight: photoH,
      srcRect: srcRect,
      dstRect: dstRect,
      hasBackground: hasBg,
      needsPreCrop: isCrop,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExportOptions &&
        other.resolutionMode == resolutionMode &&
        other.aspectRatio == aspectRatio &&
        other.fitMode == fitMode &&
        other.whiteBorder == whiteBorder &&
        other.watermark == watermark;
  }

  @override
  int get hashCode => Object.hash(
        resolutionMode,
        aspectRatio,
        fitMode,
        whiteBorder,
        watermark,
      );
}
