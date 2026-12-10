import 'package:tonecam/models/style_params.dart';

/// Menghasilkan matriks warna 4x5 (20 elemen) untuk fallback saat
/// perangkat tidak mendukung ui.ImageFilter.shader.
List<double> buildMoodColorMatrix(StyleParams params) {
  final clamped = params.clamped();
  final palette = clamped.palette / 100.0;
  if (palette <= 0.001) {
    return List<double>.from(_identityMatrix);
  }

  final tone = clamped.tone / 100.0;
  final color = clamped.color / 100.0;

  var contrast = 1.0;
  var brightness = 0.0;
  var sat = 1.0;
  var rGain = 1.0;
  var gGain = 1.0;
  var bGain = 1.0;
  var rBias = 0.0;
  var gBias = 0.0;
  var bBias = 0.0;

  switch (clamped.mood) {
    case ToneMood.natural:
      contrast = 1.04;
      sat = 1.04;
    case ToneMood.dramatic:
      contrast = 1.18;
      brightness = -8.0;
      sat = 1.10;
      bBias = 5.0;
    case ToneMood.warmAnalog:
      contrast = 1.06;
      brightness = 6.0;
      sat = 1.06;
      rGain = 1.04;
      bGain = 0.94;
      rBias = 6.0;
      gBias = 3.0;
    case ToneMood.matte:
      contrast = 0.88;
      brightness = 14.0;
      sat = 0.84;
    case ToneMood.golden:
      contrast = 1.05;
      brightness = 4.0;
      sat = 1.12;
      rGain = 1.07;
      gGain = 1.02;
      bGain = 0.90;
      rBias = 8.0;
      gBias = 4.0;
    case ToneMood.noir:
      contrast = 1.24;
      brightness = -4.0;
      sat = 0.0;
      if (color > 0.05) {
        rBias = color * 10.0;
        gBias = color * 5.0;
        bBias = -color * 6.0;
      } else if (color < -0.05) {
        rBias = color * 6.0;
        bBias = -color * 9.0;
      }
  }

  if (tone >= 0.0) {
    brightness += tone * 24.0;
    contrast *= 1.0 - tone * 0.08;
  } else {
    brightness += tone * 14.0;
    contrast *= 1.0 + (-tone) * 0.20;
  }

  if (clamped.mood != ToneMood.noir) {
    sat = (sat + color * 0.45).clamp(0.0, 2.0);
  }

  // Bangun matriks saturasi berbasis luma Rec.709 / sRGB.
  const rw = 0.299;
  const gw = 0.587;
  const bw = 0.114;
  final invSat = 1.0 - sat;

  final rSat = rw * invSat;
  final gSat = gw * invSat;
  final bSat = bw * invSat;

  final offset = (1.0 - contrast) * 127.5 + brightness;

  final m = <double>[
    (rSat + sat) * contrast * rGain,
    gSat * contrast * rGain,
    bSat * contrast * rGain,
    0.0,
    offset + rBias,
    rSat * contrast * gGain,
    (gSat + sat) * contrast * gGain,
    bSat * contrast * gGain,
    0.0,
    offset + gBias,
    rSat * contrast * bGain,
    gSat * contrast * bGain,
    (bSat + sat) * contrast * bGain,
    0.0,
    offset + bBias,
    0.0,
    0.0,
    0.0,
    1.0,
    0.0,
  ];

  // Interpolasi terhadap matriks identitas sesuai nilai Palette.
  return List<double>.generate(
    20,
    (i) => _identityMatrix[i] + (m[i] - _identityMatrix[i]) * palette,
  );
}

const List<double> _identityMatrix = <double>[
  1.0, 0.0, 0.0, 0.0, 0.0,
  0.0, 1.0, 0.0, 0.0, 0.0,
  0.0, 0.0, 1.0, 0.0, 0.0,
  0.0, 0.0, 0.0, 1.0, 0.0,
];
