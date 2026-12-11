import 'dart:ui' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/crop_preset.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/camera_zoom_helper.dart';
import 'package:tonecam/services/mood_color_matrix.dart';
import 'package:tonecam/theme/tonecam_theme.dart';

void main() {
  group('buildMoodColorMatrix', () {
    test('returns 20 finite elements for all 6 moods', () {
      for (final mood in ToneMood.values) {
        final matrix = buildMoodColorMatrix(
          StyleParams(mood: mood, tone: 15, color: -10, palette: 90),
        );
        expect(matrix.length, 20);
        for (final v in matrix) {
          expect(v.isFinite, isTrue);
        }
      }
    });

    test('returns identity matrix when palette is 0', () {
      final matrix = buildMoodColorMatrix(
        const StyleParams(
          mood: ToneMood.dramatic,
          tone: -60,
          color: 80,
          palette: 0,
        ),
      );
      expect(matrix, const <double>[
        1.0, 0.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ]);
    });
  });

  group('buildZoomStops', () {
    test('builds ultrawide, 1x, 2x, 3x, 5x when >1 camera and maxZoom >= 6', () {
      final stops = buildZoomStops(
        minZoom: 0.6,
        maxZoom: 8.0,
        backCameraCount: 2,
        isFrontCamera: false,
      );
      expect(stops.map((s) => s.label).toList(), <String>['0.6x', '1x', '2x', '3x', '5x']);
      expect(stops.first.zoomLevel, 0.6);
    });

    test('supports logical multi-lens back camera even when backCameraCount is 1', () {
      final stops = buildZoomStops(
        minZoom: 0.6,
        maxZoom: 10.0,
        backCameraCount: 1,
        isFrontCamera: false,
      );
      expect(stops.map((s) => s.label).toList(), <String>['0.6x', '1x', '2x', '3x', '5x']);
      expect(stops[1].isMainLens, isTrue);
      expect(stops.first.isMainLens, isFalse);

      expect(kMainLensFocalSteps.length, 3);
      expect(
        kMainLensFocalSteps.map((s) => s.focalLabel).toList(),
        const <String>['24mm', '28mm', '35mm'],
      );
      expect(
        kMainLensFocalSteps.map((s) => s.zoomLevel).toList(),
        const <double>[1.0, 1.2, 1.5],
      );
    });

    test('returns only wide + 1x on single lens supporting only 0.5x/0.6x', () {
      final stops06 = buildZoomStops(
        minZoom: 0.6,
        maxZoom: 1.5,
        backCameraCount: 1,
        isFrontCamera: false,
      );
      expect(stops06.map((s) => s.label).toList(), <String>['0.6x', '1x']);
      expect(stops06[1].isMainLens, isTrue);

      final stops05Front = buildZoomStops(
        minZoom: 0.5,
        maxZoom: 2.0,
        backCameraCount: 3,
        frontCameraCount: 1,
        isFrontCamera: true,
      );
      expect(stops05Front.map((s) => s.label).toList(), <String>['0.5x', '1x']);
    });

    test('provides distinct pad palettes for all 6 ToneMood presets', () {
      final palettes = ToneMood.values.map(ToneCamTheme.padPaletteForMood).toList();
      expect(palettes.length, 6);
      expect(palettes.map((p) => p.rightTint).toSet().length, 6);
      expect(palettes.map((p) => p.topColor).toSet().length, 6);
    });

    test('uses extra physical back lenses when minZoom >= 0.85', () {
      final stops = buildZoomStops(
        minZoom: 1.0,
        maxZoom: 3.0,
        backCameraCount: 3,
        isFrontCamera: false,
      );
      expect(stops.map((s) => s.label).toList(), <String>['0.6x', '1x', '2x', '3x']);
      expect(stops.first.physicalBackIndex, 1);
      expect(stops.last.physicalBackIndex, 2);
    });

    test('keeps single-lens back camera clean without fake 0.6x or 3x', () {
      final stops = buildZoomStops(
        minZoom: 1.0,
        maxZoom: 4.0,
        backCameraCount: 1,
        isFrontCamera: false,
      );
      expect(stops.map((s) => s.label).toList(), <String>['1x', '2x']);
    });

    test('supports multi-lens front camera when frontCameraCount > 1', () {
      final stops = buildZoomStops(
        minZoom: 1.0,
        maxZoom: 2.0,
        backCameraCount: 2,
        frontCameraCount: 2,
        isFrontCamera: true,
      );
      expect(stops.map((s) => s.label).toList(), <String>['0.6x', '1x', '2x']);
      expect(stops.first.physicalBackIndex, 1);
    });

    test('returns 1x only for standard single front camera', () {
      final stops = buildZoomStops(
        minZoom: 1.0,
        maxZoom: 2.0,
        backCameraCount: 2,
        frontCameraCount: 1,
        isFrontCamera: true,
      );
      expect(stops.map((s) => s.label).toList(), <String>['1x']);
    });
  });

  group('Camera models & preferences', () {
    test('CapturedPhoto JSON round-trip preserves legacy and full edit fields', () {
      final legacyPhoto = CapturedPhoto(
        id: '1700001',
        filePath:
            '/data/user/0/com.tonecam.tonecam/app_flutter/tonecam_gallery/tonecam_1.jpg',
        capturedAt: DateTime.utc(2026, 12, 10, 22, 0),
        recipeCode: 'DRM|T-20|C45|P90|G10',
      );
      expect(CapturedPhoto.fromJson(legacyPhoto.toJson()), legacyPhoto);
      expect(legacyPhoto.effectiveOriginalRecipeCode, legacyPhoto.recipeCode);

      final editedPhoto = legacyPhoto.copyWith(
        recipeCode: 'GLD|T15|C25|P100|G5',
        originalRecipeCode: legacyPhoto.recipeCode,
        rotationQuarterTurns: 5,
        flipHorizontal: true,
        cropPreset: CropPreset.fourFive,
        cropRect: const Rect.fromLTWH(0.1, 0.0, 0.8, 1.0),
        whiteBorder: true,
        watermark: false,
      );
      expect(editedPhoto.rotationQuarterTurns, 1);
      final roundTripped = CapturedPhoto.fromJson(editedPhoto.toJson());
      expect(roundTripped, editedPhoto);
    });

    test('AppPreferences defaults review to 3s and preserves shutter timer & border', () {
      const defaults = AppPreferences();
      expect(defaults.reviewDurationMs, 3000);
      expect(defaults.shutterTimerSeconds, 0);
      expect(defaults.enableWhiteBorder, isFalse);
      expect(defaults.enableWatermark, isTrue);

      for (final timerSec in <int>[0, 3, 10]) {
        final prefs = AppPreferences(
          lastStyleParams: const StyleParams(mood: ToneMood.golden, tone: 25),
          reviewDurationMs: 3000,
          shutterTimerSeconds: timerSec,
          showGrid: true,
          autoApplyStyleOnCapture: true,
          enableWhiteBorder: timerSec == 3,
          enableWatermark: timerSec != 10,
          defaultExportMode: ExportResolutionMode.fullResolution,
        );
        expect(AppPreferences.fromJson(prefs.toJson()), prefs);
      }

      final invalidTimer = AppPreferences.fromJson(
        const <String, dynamic>{'shutterTimerSeconds': 99},
      );
      expect(invalidTimer.shutterTimerSeconds, 0);
    });
  });
}
