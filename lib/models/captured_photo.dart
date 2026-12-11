import 'dart:ui' show Rect;
import 'package:flutter/foundation.dart';
import 'package:tonecam/models/crop_preset.dart';

@immutable
class CapturedPhoto {
  const CapturedPhoto({
    required this.id,
    required this.filePath,
    required this.capturedAt,
    required this.recipeCode,
    this.originalRecipeCode,
    this.rotationQuarterTurns = 0,
    this.flipHorizontal = false,
    this.cropPreset = CropPreset.original,
    this.cropRect = kFullCropRect,
    this.whiteBorder,
    this.watermark,
  });

  final String id;
  final String filePath;
  final DateTime capturedAt;
  final String recipeCode;
  final String? originalRecipeCode;
  final int rotationQuarterTurns;
  final bool flipHorizontal;
  final CropPreset cropPreset;
  final Rect cropRect;
  final bool? whiteBorder;
  final bool? watermark;

  String get effectiveOriginalRecipeCode => originalRecipeCode ?? recipeCode;

  CapturedPhoto copyWith({
    String? id,
    String? filePath,
    DateTime? capturedAt,
    String? recipeCode,
    String? originalRecipeCode,
    int? rotationQuarterTurns,
    bool? flipHorizontal,
    CropPreset? cropPreset,
    Rect? cropRect,
    bool? whiteBorder,
    bool? watermark,
  }) {
    return CapturedPhoto(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      capturedAt: capturedAt ?? this.capturedAt,
      recipeCode: recipeCode ?? this.recipeCode,
      originalRecipeCode: originalRecipeCode ?? this.originalRecipeCode,
      rotationQuarterTurns: rotationQuarterTurns != null
          ? normalizeQuarterTurns(rotationQuarterTurns)
          : this.rotationQuarterTurns,
      flipHorizontal: flipHorizontal ?? this.flipHorizontal,
      cropPreset: cropPreset ?? this.cropPreset,
      cropRect: cropRect ?? this.cropRect,
      whiteBorder: whiteBorder ?? this.whiteBorder,
      watermark: watermark ?? this.watermark,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'filePath': filePath,
      'capturedAt': capturedAt.toIso8601String(),
      'recipeCode': recipeCode,
      if (originalRecipeCode != null) 'originalRecipeCode': originalRecipeCode,
      if (rotationQuarterTurns != 0)
        'rotationQuarterTurns': normalizeQuarterTurns(rotationQuarterTurns),
      if (flipHorizontal) 'flipHorizontal': flipHorizontal,
      if (cropPreset != CropPreset.original) 'cropPreset': cropPreset.name,
      if (isNormalizedCropActive(cropRect))
        'cropRect': <String, double>{
          'l': cropRect.left,
          't': cropRect.top,
          'w': cropRect.width,
          'h': cropRect.height,
        },
      if (whiteBorder != null) 'whiteBorder': whiteBorder,
      if (watermark != null) 'watermark': watermark,
    };
  }

  factory CapturedPhoto.fromJson(Map<String, dynamic> json) {
    final capturedRaw = json['capturedAt'] as String? ?? '';
    final cropMap = json['cropRect'] as Map<String, dynamic>?;
    final Rect parsedCropRect;
    if (cropMap != null) {
      final l = ((cropMap['l'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 0.99);
      final t = ((cropMap['t'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 0.99);
      final w =
          ((cropMap['w'] as num?)?.toDouble() ?? 1.0).clamp(0.01, 1.0 - l);
      final h =
          ((cropMap['h'] as num?)?.toDouble() ?? 1.0).clamp(0.01, 1.0 - t);
      parsedCropRect = Rect.fromLTWH(l, t, w, h);
    } else {
      parsedCropRect = kFullCropRect;
    }

    return CapturedPhoto(
      id: json['id'] as String? ?? '',
      filePath: json['filePath'] as String? ?? '',
      capturedAt:
          DateTime.tryParse(capturedRaw) ?? DateTime.fromMillisecondsSinceEpoch(0),
      recipeCode: json['recipeCode'] as String? ?? 'NAT|T0|C0|P100|G0',
      originalRecipeCode: json['originalRecipeCode'] as String?,
      rotationQuarterTurns: normalizeQuarterTurns(
        json['rotationQuarterTurns'] as int? ?? 0,
      ),
      flipHorizontal: json['flipHorizontal'] as bool? ?? false,
      cropPreset: CropPreset.fromName(json['cropPreset'] as String?),
      cropRect: parsedCropRect,
      whiteBorder: json['whiteBorder'] as bool?,
      watermark: json['watermark'] as bool?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CapturedPhoto &&
        other.id == id &&
        other.filePath == filePath &&
        other.capturedAt == capturedAt &&
        other.recipeCode == recipeCode &&
        other.originalRecipeCode == originalRecipeCode &&
        other.rotationQuarterTurns == rotationQuarterTurns &&
        other.flipHorizontal == flipHorizontal &&
        other.cropPreset == cropPreset &&
        other.cropRect == cropRect &&
        other.whiteBorder == whiteBorder &&
        other.watermark == watermark;
  }

  @override
  int get hashCode => Object.hash(
        id,
        filePath,
        capturedAt,
        recipeCode,
        originalRecipeCode,
        rotationQuarterTurns,
        flipHorizontal,
        cropPreset,
        cropRect,
        whiteBorder,
        watermark,
      );
}
