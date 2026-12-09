import 'package:flutter/foundation.dart';

enum ToneMood {
  natural('NAT', 'NATURAL'),
  dramatic('DRM', 'DRAMATIC'),
  warmAnalog('WRM', 'WARM ANALOG'),
  matte('MAT', 'CLEAN MATTE'),
  golden('GLD', 'GOLDEN'),
  noir('NOI', 'NOIR');

  const ToneMood(this.code, this.label);

  final String code;
  final String label;

  static ToneMood? tryFromCode(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final mood in ToneMood.values) {
      if (mood.code == normalized) return mood;
    }
    return null;
  }

  static ToneMood fromIndex(int index) {
    if (index < 0 || index >= ToneMood.values.length) {
      return ToneMood.natural;
    }
    return ToneMood.values[index];
  }
}

@immutable
class StyleParams {
  const StyleParams({
    this.mood = ToneMood.natural,
    this.tone = 0.0,
    this.color = 0.0,
    this.palette = 100.0,
    this.grain = 0.0,
    this.skinProtect = true,
  });

  static const StyleParams defaults = StyleParams();

  final ToneMood mood;
  final double tone;
  final double color;
  final double palette;
  final double grain;
  final bool skinProtect;

  bool get isDefault =>
      mood == ToneMood.natural &&
      tone.round() == 0 &&
      color.round() == 0 &&
      palette.round() == 100 &&
      grain.round() == 0 &&
      skinProtect;

  StyleParams clamped() {
    return StyleParams(
      mood: mood,
      tone: tone.clamp(-100.0, 100.0).toDouble(),
      color: color.clamp(-100.0, 100.0).toDouble(),
      palette: palette.clamp(0.0, 100.0).toDouble(),
      grain: grain.clamp(0.0, 100.0).toDouble(),
      skinProtect: skinProtect,
    );
  }

  StyleParams resetToneColor() {
    return copyWith(tone: 0.0, color: 0.0);
  }

  StyleParams copyWith({
    ToneMood? mood,
    double? tone,
    double? color,
    double? palette,
    double? grain,
    bool? skinProtect,
  }) {
    return StyleParams(
      mood: mood ?? this.mood,
      tone: (tone ?? this.tone).clamp(-100.0, 100.0).toDouble(),
      color: (color ?? this.color).clamp(-100.0, 100.0).toDouble(),
      palette: (palette ?? this.palette).clamp(0.0, 100.0).toDouble(),
      grain: (grain ?? this.grain).clamp(0.0, 100.0).toDouble(),
      skinProtect: skinProtect ?? this.skinProtect,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'mood': mood.code,
      'tone': tone,
      'color': color,
      'palette': palette,
      'grain': grain,
      'skinProtect': skinProtect,
    };
  }

  factory StyleParams.fromJson(Map<String, dynamic> json) {
    final moodRaw = json['mood'] as String? ?? 'NAT';
    return StyleParams(
      mood: ToneMood.tryFromCode(moodRaw) ?? ToneMood.natural,
      tone: (json['tone'] as num?)?.toDouble() ?? 0.0,
      color: (json['color'] as num?)?.toDouble() ?? 0.0,
      palette: (json['palette'] as num?)?.toDouble() ?? 100.0,
      grain: (json['grain'] as num?)?.toDouble() ?? 0.0,
      skinProtect: json['skinProtect'] as bool? ?? true,
    ).clamped();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StyleParams &&
        other.mood == mood &&
        other.tone == tone &&
        other.color == color &&
        other.palette == palette &&
        other.grain == grain &&
        other.skinProtect == skinProtect;
  }

  @override
  int get hashCode => Object.hash(mood, tone, color, palette, grain, skinProtect);
}
