import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;
import 'package:flutter/foundation.dart';

enum CropPreset {
  original('Original', null),
  free('Free / Custom', null),
  square('1:1', 1.0),
  fourFive('4:5', 4.0 / 5.0),
  threeFour('3:4', 3.0 / 4.0),
  fourThree('4:3', 4.0 / 3.0),
  twoThree('2:3', 2.0 / 3.0),
  threeTwo('3:2', 3.0 / 2.0),
  nineSixteen('9:16', 9.0 / 16.0),
  sixteenNine('16:9', 16.0 / 9.0),
  twentyOneNine('21:9', 21.0 / 9.0);

  const CropPreset(this.label, this.aspectRatio);

  final String label;
  final double? aspectRatio;

  static CropPreset fromName(String? raw) {
    for (final preset in CropPreset.values) {
      if (preset.name == raw) return preset;
    }
    return CropPreset.original;
  }
}

enum CropHandle { topLeft, topRight, bottomLeft, bottomRight }

const Rect kFullCropRect = Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);

int normalizeQuarterTurns(int turns) => ((turns % 4) + 4) % 4;

Rect rotateNormalizedCropRect(Rect rect, int deltaQuarterTurns) {
  final steps = normalizeQuarterTurns(deltaQuarterTurns);
  var current = rect;
  for (var i = 0; i < steps; i++) {
    current = Rect.fromLTRB(
      (1.0 - current.bottom).clamp(0.0, 1.0),
      current.left.clamp(0.0, 1.0),
      (1.0 - current.top).clamp(0.0, 1.0),
      current.right.clamp(0.0, 1.0),
    );
  }
  return current;
}

bool isNormalizedCropActive(Rect rect) {
  return rect.left > 0.001 ||
      rect.top > 0.001 ||
      rect.right < 0.999 ||
      rect.bottom < 0.999;
}

@immutable
class CropResult {
  const CropResult({
    required this.preset,
    required this.normalizedRect,
    this.rotationQuarterTurns = 0,
  });

  final CropPreset preset;
  final Rect normalizedRect;
  final int rotationQuarterTurns;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CropResult &&
        other.preset == preset &&
        other.normalizedRect == normalizedRect &&
        other.rotationQuarterTurns == rotationQuarterTurns;
  }

  @override
  int get hashCode => Object.hash(preset, normalizedRect, rotationQuarterTurns);
}

/// Menghitung kotak crop terbesar di tengah foto dalam koordinat ternormalisasi [0..1].
Rect computeCenteredCropRect({
  required double imageAspect,
  required CropPreset preset,
}) {
  final targetAspect = preset.aspectRatio;
  if (targetAspect == null || imageAspect <= 0) {
    return kFullCropRect;
  }

  final normRatio = targetAspect / imageAspect;
  final double w;
  final double h;
  if (normRatio >= 1.0) {
    w = 1.0;
    h = (1.0 / normRatio).clamp(0.05, 1.0);
  } else {
    h = 1.0;
    w = normRatio.clamp(0.05, 1.0);
  }

  final left = ((1.0 - w) / 2.0).clamp(0.0, 1.0 - w);
  final top = ((1.0 - h) / 2.0).clamp(0.0, 1.0 - h);
  return Rect.fromLTWH(left, top, w, h);
}

Rect moveCropRect(Rect current, Offset normalizedDelta) {
  final w = current.width.clamp(0.01, 1.0);
  final h = current.height.clamp(0.01, 1.0);
  final nextLeft = (current.left + normalizedDelta.dx).clamp(0.0, 1.0 - w);
  final nextTop = (current.top + normalizedDelta.dy).clamp(0.0, 1.0 - h);
  return Rect.fromLTWH(nextLeft, nextTop, w, h);
}

Rect resizeCropRect({
  required Rect current,
  required CropHandle handle,
  required Offset normalizedDelta,
  required double imageAspect,
  required double? lockedAspectRatio,
  double minSpan = 0.14,
}) {
  if (lockedAspectRatio == null) {
    var left = current.left;
    var top = current.top;
    var right = current.right;
    var bottom = current.bottom;

    switch (handle) {
      case CropHandle.topLeft:
        left = (left + normalizedDelta.dx).clamp(0.0, right - minSpan);
        top = (top + normalizedDelta.dy).clamp(0.0, bottom - minSpan);
      case CropHandle.topRight:
        right = (right + normalizedDelta.dx).clamp(left + minSpan, 1.0);
        top = (top + normalizedDelta.dy).clamp(0.0, bottom - minSpan);
      case CropHandle.bottomLeft:
        left = (left + normalizedDelta.dx).clamp(0.0, right - minSpan);
        bottom = (bottom + normalizedDelta.dy).clamp(top + minSpan, 1.0);
      case CropHandle.bottomRight:
        right = (right + normalizedDelta.dx).clamp(left + minSpan, 1.0);
        bottom = (bottom + normalizedDelta.dy).clamp(top + minSpan, 1.0);
    }

    return Rect.fromLTRB(left, top, right, bottom);
  }

  final normRatio = (lockedAspectRatio / math.max(0.01, imageAspect))
      .clamp(0.05, 20.0);

  final double anchorX;
  final double anchorY;
  final double cursorX;
  final double cursorY;
  final double maxW;
  final double maxH;

  switch (handle) {
    case CropHandle.topLeft:
      anchorX = current.right;
      anchorY = current.bottom;
      cursorX = current.left + normalizedDelta.dx;
      cursorY = current.top + normalizedDelta.dy;
      maxW = anchorX;
      maxH = anchorY;
    case CropHandle.topRight:
      anchorX = current.left;
      anchorY = current.bottom;
      cursorX = current.right + normalizedDelta.dx;
      cursorY = current.top + normalizedDelta.dy;
      maxW = 1.0 - anchorX;
      maxH = anchorY;
    case CropHandle.bottomLeft:
      anchorX = current.right;
      anchorY = current.top;
      cursorX = current.left + normalizedDelta.dx;
      cursorY = current.bottom + normalizedDelta.dy;
      maxW = anchorX;
      maxH = 1.0 - anchorY;
    case CropHandle.bottomRight:
      anchorX = current.left;
      anchorY = current.top;
      cursorX = current.right + normalizedDelta.dx;
      cursorY = current.bottom + normalizedDelta.dy;
      maxW = 1.0 - anchorX;
      maxH = 1.0 - anchorY;
  }

  final desiredW = (handle == CropHandle.topLeft || handle == CropHandle.bottomLeft)
      ? (anchorX - cursorX)
      : (cursorX - anchorX);
  final desiredH = (handle == CropHandle.topLeft || handle == CropHandle.topRight)
      ? (anchorY - cursorY)
      : (cursorY - anchorY);

  final candidateW =
      normalizedDelta.dx.abs() >= normalizedDelta.dy.abs() * normRatio
          ? desiredW
          : desiredH * normRatio;

  final maxAllowedW = math.min(maxW, maxH * normRatio);
  final minAllowedW = math.min(
    maxAllowedW,
    normRatio >= 1.0 ? minSpan * normRatio : minSpan,
  );
  final w = candidateW.clamp(minAllowedW, maxAllowedW);
  final h = w / normRatio;

  return switch (handle) {
    CropHandle.topLeft => Rect.fromLTRB(anchorX - w, anchorY - h, anchorX, anchorY),
    CropHandle.topRight => Rect.fromLTRB(anchorX, anchorY - h, anchorX + w, anchorY),
    CropHandle.bottomLeft => Rect.fromLTRB(anchorX - w, anchorY, anchorX, anchorY + h),
    CropHandle.bottomRight => Rect.fromLTRB(anchorX, anchorY, anchorX + w, anchorY + h),
  };
}
