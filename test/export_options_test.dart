import 'dart:ui' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/export_options.dart';

void main() {
  group('ExportOptions.computeLayout', () {
    test('Social Sharp computes 1080px outputs for Original, 4:5, and 9:16', () {
      const orig = ExportOptions(
        resolutionMode: ExportResolutionMode.socialSharp,
        aspectRatio: ExportAspectRatio.original,
      );
      final origLayout = orig.computeLayout(4000, 3000);
      expect(origLayout.outputWidth, 1080);
      expect(origLayout.outputHeight, 810);
      expect(origLayout.hasBackground, isFalse);
      expect(origLayout.needsPreCrop, isFalse);

      const fourFive = ExportOptions(
        resolutionMode: ExportResolutionMode.socialSharp,
        aspectRatio: ExportAspectRatio.fourFive,
        fitMode: ExportFitMode.crop,
      );
      final fourFiveLayout = fourFive.computeLayout(4000, 3000);
      expect(fourFiveLayout.outputWidth, 1080);
      expect(fourFiveLayout.outputHeight, 1350);
      expect(fourFiveLayout.needsPreCrop, isTrue);
      expect(fourFiveLayout.srcRect.width, closeTo(2400, 0.5));
      expect(fourFiveLayout.srcRect.height, 3000);

      const nineSixteen = ExportOptions(
        resolutionMode: ExportResolutionMode.socialSharp,
        aspectRatio: ExportAspectRatio.nineSixteen,
        fitMode: ExportFitMode.fit,
      );
      final nineSixteenLayout = nineSixteen.computeLayout(4000, 3000);
      expect(nineSixteenLayout.outputWidth, 1080);
      expect(nineSixteenLayout.outputHeight, 1920);
      expect(nineSixteenLayout.hasBackground, isTrue);
      expect(nineSixteenLayout.needsPreCrop, isFalse);
    });

    test('Full Resolution respects 4096px GPU texture cap', () {
      const full = ExportOptions(
        resolutionMode: ExportResolutionMode.fullResolution,
        aspectRatio: ExportAspectRatio.original,
      );
      final layout = full.computeLayout(6000, 4000);
      expect(layout.outputWidth, 4096);
      expect(layout.outputHeight, 2731);

      final smallLayout = full.computeLayout(2400, 1800);
      expect(smallLayout.outputWidth, 2400);
      expect(smallLayout.outputHeight, 1800);
    });

    test('White border insets photo destination rect by 6% of shorter side', () {
      const bordered = ExportOptions(
        resolutionMode: ExportResolutionMode.socialSharp,
        aspectRatio: ExportAspectRatio.fourFive,
        fitMode: ExportFitMode.crop,
        whiteBorder: true,
      );
      final layout = bordered.computeLayout(4000, 3000);
      // 6% dari 1080 = 64.8 -> 65px per sisi -> photoTargetWidth = 1080 - 130 = 950.
      expect(layout.hasBackground, isTrue);
      expect(layout.dstRect.left, 65.0);
      expect(layout.dstRect.top, 65.0);
      expect(layout.photoTargetWidth, 950);
      expect(layout.photoTargetHeight, 1220);
      expect(bordered.watermark, isTrue);
      expect(bordered.copyWith(watermark: false).watermark, isFalse);
    });

    test('normalizedCropRect restricts source rect and output dimensions', () {
      const croppedFull = ExportOptions(
        resolutionMode: ExportResolutionMode.fullResolution,
        normalizedCropRect: Rect.fromLTWH(0.25, 0.1, 0.5, 0.75),
      );
      final fullLayout = croppedFull.computeLayout(4000, 2000);
      expect(fullLayout.needsPreCrop, isTrue);
      expect(fullLayout.srcRect.left, 1000.0);
      expect(fullLayout.srcRect.top, 200.0);
      expect(fullLayout.srcRect.width, 2000.0);
      expect(fullLayout.srcRect.height, 1500.0);
      expect(fullLayout.outputWidth, 2000);
      expect(fullLayout.outputHeight, 1500);

      const croppedSocial = ExportOptions(
        resolutionMode: ExportResolutionMode.socialSharp,
        normalizedCropRect: Rect.fromLTWH(0.25, 0.1, 0.5, 0.75),
        whiteBorder: true,
      );
      final socialLayout = croppedSocial.computeLayout(4000, 2000);
      expect(socialLayout.outputWidth, 1080);
      expect(socialLayout.outputHeight, 810);
      expect(socialLayout.hasBackground, isTrue);
    });
  });
}
