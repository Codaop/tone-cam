import 'dart:ui' as ui;
import 'package:tonecam/models/style_params.dart';

class ShaderService {
  ShaderService._();

  static final ShaderService instance = ShaderService._();
  static const String assetPath = 'shaders/photo_style.frag';

  ui.FragmentProgram? _cachedProgram;

  Future<ui.FragmentProgram> loadProgram() async {
    return _cachedProgram ??= await ui.FragmentProgram.fromAsset(assetPath);
  }

  /// Sinkron dengan urutan uniform di shaders/photo_style.frag:
  /// 0,1: uResolution | 2: uTone | 3: uColor | 4: uPalette | 5: uMoodId | 6: uGrain | 7: uSkinProtect | sampler 0: uTexture.
  void applyStyleUniforms(
    ui.FragmentShader shader,
    StyleParams params, {
    ui.Size? resolution,
    ui.Image? image,
  }) {
    if (resolution != null) {
      shader.setFloat(0, resolution.width);
      shader.setFloat(1, resolution.height);
    }
    shader.setFloat(2, (params.tone / 100.0).clamp(-1.0, 1.0).toDouble());
    shader.setFloat(3, (params.color / 100.0).clamp(-1.0, 1.0).toDouble());
    shader.setFloat(4, (params.palette / 100.0).clamp(0.0, 1.0).toDouble());
    shader.setFloat(5, params.mood.index.toDouble());
    shader.setFloat(6, (params.grain / 100.0).clamp(0.0, 1.0).toDouble());
    shader.setFloat(7, params.skinProtect ? 1.0 : 0.0);
    if (image != null) {
      shader.setImageSampler(0, image);
    }
  }
}
