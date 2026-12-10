import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/app_preferences.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/mood_color_matrix.dart';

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

  group('Camera models & preferences', () {
    test('CapturedPhoto JSON round-trip preserves fields', () {
      final photo = CapturedPhoto(
        id: '1700001',
        filePath: '/data/user/0/com.tonecam.tonecam/app_flutter/tonecam_gallery/tonecam_1.jpg',
        capturedAt: DateTime.utc(2026, 12, 10, 22, 0),
        recipeCode: 'DRM|T-20|C45|P90|G10',
      );
      expect(CapturedPhoto.fromJson(photo.toJson()), photo);
    });

    test('AppPreferences preserves camera review duration and autoApplyStyle', () {
      for (final duration in <int>[0, 1000, 2000, 3000]) {
        final prefs = AppPreferences(
          lastStyleParams: const StyleParams(mood: ToneMood.golden, tone: 25),
          reviewDurationMs: duration,
          showGrid: true,
          autoApplyStyleOnCapture: duration != 0,
          defaultExportMode: ExportResolutionMode.fullResolution,
        );
        expect(AppPreferences.fromJson(prefs.toJson()), prefs);
      }
    });
  });
}
