import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/style_params.dart';
import 'package:tonecam/services/recipe_codec.dart';

void main() {
  group('RecipeCodec', () {
    test('encodes and decodes all 6 moods with default skinProtect', () {
      for (final mood in ToneMood.values) {
        final params = StyleParams(
          mood: mood,
          tone: -53,
          color: 98,
          palette: 96,
          grain: 15,
          skinProtect: true,
        );
        final encoded = RecipeCodec.encode(params);
        expect(encoded, '${mood.code}|T-53|C98|P96|G15');
        expect(RecipeCodec.decode(encoded), params);
      }
    });

    test('encodes and decodes skinProtect false with S0 suffix', () {
      const params = StyleParams(
        mood: ToneMood.warmAnalog,
        tone: 24,
        color: -18,
        palette: 80,
        grain: 42,
        skinProtect: false,
      );
      final encoded = RecipeCodec.encode(params);
      expect(encoded, 'WRM|T24|C-18|P80|G42|S0');
      expect(RecipeCodec.decode(encoded), params);
    });

    test('parses case-insensitive input with whitespace and clamps extremes', () {
      final parsed = RecipeCodec.decode('  drm | t-250 | c180 | p150 | g-10 | s1 ');
      expect(parsed.mood, ToneMood.dramatic);
      expect(parsed.tone, -100.0);
      expect(parsed.color, 100.0);
      expect(parsed.palette, 100.0);
      expect(parsed.grain, 0.0);
      expect(parsed.skinProtect, isTrue);
    });

    test('throws FormatException on invalid formats', () {
      expect(() => RecipeCodec.decode(''), throwsFormatException);
      expect(() => RecipeCodec.decode('ABC|T0|C0|P100|G0'), throwsFormatException);
      expect(() => RecipeCodec.decode('DRM|T0|C0|P100'), throwsFormatException);
      expect(() => RecipeCodec.decode('DRM|X0|C0|P100|G0'), throwsFormatException);
      expect(() => RecipeCodec.decode('DRM|T0|C0|P100|G0|S9'), throwsFormatException);
      expect(RecipeCodec.tryDecode('invalid'), isNull);
    });
  });
}
