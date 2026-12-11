import 'dart:math' as math;
import 'dart:ui' show Rect;
import 'package:flutter/foundation.dart';
import 'package:tonecam/models/crop_preset.dart';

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
    this.normalizedCropRect = kFullCropRect,
  });

  static const int maxGpuDimension = 4096;
  static const int socialWidth = 1080;
  static const double borderRatio = 0.06;

  final ExportResolutionMode resolutionMode;
  final ExportAspectRatio aspectRatio;
  final ExportFitMode fitMode;
  final bool whiteBorder;
  final bool watermark;
  final Rect normalizedCropRect;

  ExportOptions copyWith({
    ExportResolutionMode? resolutionMode,
    ExportAspectRatio? aspectRatio,
    ExportFitMode? fitMode,
    bool? whiteBorder,
    bool? watermark,
    Rect? normalizedCropRect,
  }) {
    return ExportOptions(
      resolutionMode: resolutionMode ?? this.resolutionMode,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      fitMode: fitMode ?? this.fitMode,
      whiteBorder: whiteBorder ?? this.whiteBorder,
      watermark: watermark ?? this.watermark,
      normalizedCropRect: normalizedCropRect ?? this.normalizedCropRect,
    );
  }

  ExportLayout computeLayout(int srcWidth, int srcHeight) {
    assert(srcWidth > 0 && srcHeight > 0);
    final rawW = srcWidth.toDouble();
    final rawH = srcHeight.toDouble();

    final cropL = (rawW * normalizedCropRect.left).clamp(0.0, rawW - 1.0);
    final cropT = (rawH * normalizedCropRect.top).clamp(0.0, rawH - 1.0);
    final cropW = (rawW * normalizedCropRect.width).clamp(1.0, rawW - cropL);
    final cropH = (rawH * normalizedCropRect.height).clamp(1.0, rawH - cropT);
    final hasCustomCrop = isNormalizedCropActive(normalizedCropRect);

    final effSrcW = cropW.round().clamp(1, srcWidth);
    final effSrcH = cropH.round().clamp(1, srcHeight);
    final srcAspect = cropW / cropH;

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
        final maxSide = math.max(effSrcW, effSrcH);
        if (maxSide <= maxGpuDimension) {
          outW = effSrcW;
          outH = effSrcH;
        } else {
          final scale = maxGpuDimension / maxSide;
          outW = (cropW * scale).round().clamp(1, maxGpuDimension);
          outH = (cropH * scale).round().clamp(1, maxGpuDimension);
        }
      } else if (fitMode == ExportFitMode.fit) {
        if (srcAspect > targetAspect) {
          final w = math.min(effSrcW, maxGpuDimension);
          final h = (w / targetAspect).round();
          if (h <= maxGpuDimension) {
            outW = w;
            outH = h;
          } else {
            outH = maxGpuDimension;
            outW =
                (maxGpuDimension * targetAspect).round().clamp(1, maxGpuDimension);
          }
        } else {
          final h = math.min(effSrcH, maxGpuDimension);
          final w = (h * targetAspect).round();
          if (w <= maxGpuDimension) {
            outW = w;
            outH = h;
          } else {
            outW = maxGpuDimension;
            outH =
                (maxGpuDimension / targetAspect).round().clamp(1, maxGpuDimension);
          }
        }
      } else {
        if (srcAspect > targetAspect) {
          final h = math.min(effSrcH, maxGpuDimension);
          final w = (h * targetAspect).round().clamp(1, maxGpuDimension);
          outW = w;
          outH = h;
        } else {
          final w = math.min(effSrcW, maxGpuDimension);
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

    final bool isAspectCrop =
        aspectRatio != ExportAspectRatio.original && fitMode == ExportFitMode.crop;

    final Rect srcRect;
    final Rect dstRect;

    if (!isAspectCrop) {
      srcRect = Rect.fromLTWH(cropL, cropT, cropW, cropH);
      final scale = math.min(innerRect.width / cropW, innerRect.height / cropH);
      final dstW = cropW * scale;
      final dstH = cropH * scale;
      final dstX = innerRect.left + (innerRect.width - dstW) / 2.0;
      final dstY = innerRect.top + (innerRect.height - dstH) / 2.0;
      dstRect = Rect.fromLTWH(dstX, dstY, dstW, dstH);
    } else {
      dstRect = innerRect;
      final innerAspect = innerRect.width / innerRect.height;
      if (srcAspect > innerAspect) {
        final subCropW = cropH * innerAspect;
        final subCropX = cropL + (cropW - subCropW) / 2.0;
        srcRect = Rect.fromLTWH(subCropX, cropT, subCropW, cropH);
      } else {
        final subCropH = cropW / innerAspect;
        final subCropY = cropT + (cropH - subCropH) / 2.0;
        srcRect = Rect.fromLTWH(cropL, subCropY, cropW, subCropH);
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
      needsPreCrop: isAspectCrop || hasCustomCrop,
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
        other.watermark == watermark &&
        other.normalizedCropRect == normalizedCropRect;
  }

  @override
  int get hashCode => Object.hash(
        resolutionMode,
        aspectRatio,
        fitMode,
        whiteBorder,
        watermark,
        normalizedCropRect,
      );
}
