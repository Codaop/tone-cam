import 'package:flutter_test/flutter_test.dart';
import 'package:tonecam/models/saved_recipe.dart';
import 'package:tonecam/models/style_params.dart';

void main() {
  group('StyleParams', () {
    test('defaults and isDefault check', () {
      const defaults = StyleParams.defaults;
      expect(defaults.mood, ToneMood.natural);
      expect(defaults.tone, 0.0);
      expect(defaults.color, 0.0);
      expect(defaults.palette, 100.0);
      expect(defaults.grain, 0.0);
      expect(defaults.skinProtect, isTrue);
      expect(defaults.isDefault, isTrue);

      final modified = defaults.copyWith(tone: -20);
      expect(modified.isDefault, isFalse);
      expect(modified.resetToneColor().isDefault, isTrue);
    });

    test('clamps values within valid bounds on copyWith and JSON round-trip', () {
      const raw = StyleParams(
        mood: ToneMood.noir,
        tone: 500,
        color: -500,
        palette: 200,
        grain: -25,
        skinProtect: false,
      );
      final clamped = raw.clamped();
      expect(clamped.tone, 100.0);
      expect(clamped.color, -100.0);
      expect(clamped.palette, 100.0);
      expect(clamped.grain, 0.0);
      expect(clamped.skinProtect, isFalse);

      final roundTrip = StyleParams.fromJson(clamped.toJson());
      expect(roundTrip, clamped);
    });

    test('SavedRecipe JSON round-trip preserves fields', () {
      final recipe = SavedRecipe(
        id: '123',
        name: 'Kopi Pagi',
        params: const StyleParams(
          mood: ToneMood.warmAnalog,
          tone: 12,
          color: 18,
          palette: 85,
          grain: 20,
          skinProtect: true,
        ),
        createdAt: DateTime.utc(2026, 12, 8, 12, 0),
      );
      final restored = SavedRecipe.fromJson(recipe.toJson());
      expect(restored, recipe);
    });
  });
}
