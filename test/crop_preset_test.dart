import 'dart:ui' show Offset, Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/crop_preset.dart';

void main() {
  group('CropPreset & geometry helpers', () {
    test('defines all 11 required presets with accurate labels', () {
      expect(
        CropPreset.values.map((p) => p.label).toList(),
        const <String>[
          'Original',
          'Free / Custom',
          '1:1',
          '4:5',
          '3:4',
          '4:3',
          '2:3',
          '3:2',
          '9:16',
          '16:9',
          '21:9',
        ],
      );
      expect(CropPreset.original.aspectRatio, isNull);
      expect(CropPreset.free.aspectRatio, isNull);
      expect(CropPreset.twentyOneNine.aspectRatio, closeTo(21.0 / 9.0, 0.0001));
    });

    test('computeCenteredCropRect matches target visual aspect inside [0..1]', () {
      const imageAspect = 4.0 / 3.0;
      for (final preset in CropPreset.values) {
        final rect = computeCenteredCropRect(
          imageAspect: imageAspect,
          preset: preset,
        );
        expect(rect.left, greaterThanOrEqualTo(0.0));
        expect(rect.top, greaterThanOrEqualTo(0.0));
        expect(rect.right, lessThanOrEqualTo(1.0001));
        expect(rect.bottom, lessThanOrEqualTo(1.0001));
        if (preset.aspectRatio != null) {
          final visualAspect = (rect.width * imageAspect) / rect.height;
          expect(visualAspect, closeTo(preset.aspectRatio!, 0.001));
        }
      }
      expect(isNormalizedCropActive(kFullCropRect), isFalse);
      expect(
        isNormalizedCropActive(
          computeCenteredCropRect(
            imageAspect: imageAspect,
            preset: CropPreset.twentyOneNine,
          ),
        ),
        isTrue,
      );
    });

    test('moveCropRect & resizeCropRect clamp inside [0..1] and honor lock', () {
      const initial = Rect.fromLTWH(0.2, 0.2, 0.5, 0.5);
      final moved = moveCropRect(initial, const Offset(0.9, -0.5));
      expect(moved.left, closeTo(0.5, 0.0001));
      expect(moved.top, closeTo(0.0, 0.0001));
      expect(moved.width, closeTo(0.5, 0.0001));
      expect(moved.height, closeTo(0.5, 0.0001));

      final resizedFree = resizeCropRect(
        current: initial,
        handle: CropHandle.topLeft,
        normalizedDelta: const Offset(0.6, 0.6),
        imageAspect: 1.0,
        lockedAspectRatio: null,
        minSpan: 0.14,
      );
      expect(resizedFree.width, closeTo(0.14, 0.0001));
      expect(resizedFree.height, closeTo(0.14, 0.0001));

      const imageAspect = 3.0 / 4.0;
      final lockedStart = computeCenteredCropRect(
        imageAspect: imageAspect,
        preset: CropPreset.fourFive,
      );
      final resizedLocked = resizeCropRect(
        current: lockedStart,
        handle: CropHandle.bottomRight,
        normalizedDelta: const Offset(-0.2, -0.15),
        imageAspect: imageAspect,
        lockedAspectRatio: CropPreset.fourFive.aspectRatio,
      );
      expect(
        (resizedLocked.width * imageAspect) / resizedLocked.height,
        closeTo(4.0 / 5.0, 0.001),
      );
      expect(resizedLocked.right, lessThanOrEqualTo(1.0001));
      expect(resizedLocked.bottom, lessThanOrEqualTo(1.0001));
    });

    test('rotate helpers normalize turns and rotate crop rects accurately', () {
      expect(CropPreset.fromName('fourFive'), CropPreset.fourFive);
      expect(CropPreset.fromName('unknown'), CropPreset.original);

      expect(normalizeQuarterTurns(-1), 3);
      expect(normalizeQuarterTurns(4), 0);
      expect(normalizeQuarterTurns(5), 1);

      const box = Rect.fromLTRB(0.1, 0.2, 0.4, 0.7);
      final rot90 = rotateNormalizedCropRect(box, 1);
      expect(rot90.left, closeTo(0.3, 0.0001));
      expect(rot90.top, closeTo(0.1, 0.0001));
      expect(rot90.right, closeTo(0.8, 0.0001));
      expect(rot90.bottom, closeTo(0.4, 0.0001));

      final rot180 = rotateNormalizedCropRect(box, 2);
      expect(rot180.left, closeTo(0.6, 0.0001));
      expect(rot180.top, closeTo(0.3, 0.0001));
      expect(rot180.right, closeTo(0.9, 0.0001));
      expect(rot180.bottom, closeTo(0.8, 0.0001));

      final roundTrip = rotateNormalizedCropRect(box, 4);
      expect(roundTrip.left, closeTo(box.left, 0.0001));
      expect(roundTrip.top, closeTo(box.top, 0.0001));
      expect(roundTrip.right, closeTo(box.right, 0.0001));
      expect(roundTrip.bottom, closeTo(box.bottom, 0.0001));

      const r1 = CropResult(
        preset: CropPreset.fourFive,
        normalizedRect: box,
        rotationQuarterTurns: 1,
      );
      const r2 = CropResult(
        preset: CropPreset.fourFive,
        normalizedRect: box,
        rotationQuarterTurns: 3,
      );
      expect(r1 == r2, isFalse);
    });
  });
}
