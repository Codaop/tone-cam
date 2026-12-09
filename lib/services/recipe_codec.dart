import 'package:tonecam/models/style_params.dart';

class RecipeCodec {
  RecipeCodec._();

  static String encode(StyleParams params) {
    final clamped = params.clamped();
    final t = clamped.tone.round();
    final c = clamped.color.round();
    final p = clamped.palette.round();
    final g = clamped.grain.round();
    final base = '${clamped.mood.code}|T$t|C$c|P$p|G$g';
    return clamped.skinProtect ? base : '$base|S0';
  }

  static StyleParams decode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Kode resep tidak boleh kosong.');
    }

    final parts = trimmed.split('|').map((part) => part.trim()).toList();
    if (parts.length != 5 && parts.length != 6) {
      throw const FormatException(
        'Format resep harus seperti DRM|T-53|C98|P96|G15.',
      );
    }

    final mood = ToneMood.tryFromCode(parts[0]);
    if (mood == null) {
      throw FormatException('Kode Mood "${parts[0]}" tidak dikenali.');
    }

    final tone = _parseMetric(parts[1], 'T').clamp(-100, 100).toDouble();
    final color = _parseMetric(parts[2], 'C').clamp(-100, 100).toDouble();
    final palette = _parseMetric(parts[3], 'P').clamp(0, 100).toDouble();
    final grain = _parseMetric(parts[4], 'G').clamp(0, 100).toDouble();

    var skinProtect = true;
    if (parts.length == 6) {
      final skinVal = _parseMetric(parts[5], 'S');
      if (skinVal != 0 && skinVal != 1) {
        throw FormatException('Nilai Skin Guard "${parts[5]}" harus S0 atau S1.');
      }
      skinProtect = skinVal == 1;
    }

    return StyleParams(
      mood: mood,
      tone: tone,
      color: color,
      palette: palette,
      grain: grain,
      skinProtect: skinProtect,
    );
  }

  static StyleParams? tryDecode(String raw) {
    try {
      return decode(raw);
    } on FormatException {
      return null;
    }
  }

  static int _parseMetric(String token, String prefix) {
    final upper = token.toUpperCase();
    if (!upper.startsWith(prefix) || upper.length < 2) {
      throw FormatException('Segmen "$token" harus diawali "$prefix".');
    }
    final numStr = upper.substring(1);
    final value = int.tryParse(numStr);
    if (value == null) {
      throw FormatException('Angka tidak valid pada segmen "$token".');
    }
    return value;
  }
}
