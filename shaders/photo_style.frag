#version 460 core
#include <flutter/runtime_effect.glsl>

// Urutan uniform wajib sinkron 100% dengan ShaderService & ui.ImageFilter.shader.
uniform vec2 uResolution;
uniform float uTone;
uniform float uColor;
uniform float uPalette;
uniform float uMoodId;
uniform float uGrain;
uniform float uSkinProtect;
uniform sampler2D uTexture;

out vec4 fragColor;

float luminance(vec3 c) {
  return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 applySCurve(vec3 c, float strength) {
  vec3 clamped = clamp(c, 0.0, 1.0);
  vec3 curved = clamped * clamped * (3.0 - 2.0 * clamped);
  return mix(clamped, curved, strength);
}

// Deteksi elips lembut di ruang warna YCbCr agar objek non-manusia tetap alami.
float computeSkinMask(vec3 rgb) {
  float cb = 0.5 - 0.168736 * rgb.r - 0.331264 * rgb.g + 0.5 * rgb.b;
  float cr = 0.5 + 0.5 * rgb.r - 0.418688 * rgb.g - 0.081312 * rgb.b;
  float y = luminance(rgb);
  vec2 delta = vec2((cb - 0.435) / 0.055, (cr - 0.610) / 0.065);
  float dist = length(delta);
  float chromaMask = 1.0 - smoothstep(0.65, 1.45, dist);
  float lumaMask = smoothstep(0.08, 0.20, y) * (1.0 - smoothstep(0.85, 0.98, y));
  return clamp(chromaMask * lumaMask, 0.0, 1.0);
}

vec3 adjustVibranceSaturation(vec3 c, float amount, float skinDamp) {
  float luma = luminance(c);
  float maxC = max(c.r, max(c.g, c.b));
  float minC = min(c.r, min(c.g, c.b));
  float sat = maxC - minC;
  float factor = amount >= 0.0
      ? 1.0 + amount * (0.65 - 0.30 * sat) * (1.0 - skinDamp)
      : 1.0 + amount * 0.65 * (1.0 - skinDamp * 0.6);
  return clamp(mix(vec3(luma), c, max(factor, 0.0)), 0.0, 1.0);
}

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec3 applyMood(vec3 orig, float moodId, float skinWeight) {
  vec3 c = orig;

  if (moodId < 0.5) {
    // 0: Natural (NAT)
    c = applySCurve(c, 0.08);
    c = adjustVibranceSaturation(c, 0.06, skinWeight);
  } else if (moodId < 1.5) {
    // 1: Dramatic (DRM)
    c = applySCurve(c, 0.38);
    float luma = luminance(c);
    vec3 shadowTint = vec3(-0.025, 0.005, 0.032) * (1.0 - smoothstep(0.0, 0.55, luma));
    vec3 hiTint = vec3(0.015, 0.010, -0.005) * smoothstep(0.55, 1.0, luma);
    c = clamp(c + shadowTint * (1.0 - skinWeight * 0.7) + hiTint, 0.0, 1.0);
    c = adjustVibranceSaturation(c, 0.14, skinWeight);
  } else if (moodId < 2.5) {
    // 2: Warm Analog (WRM)
    c = mix(vec3(0.028, 0.024, 0.020), vec3(0.985, 0.975, 0.950), c);
    c = applySCurve(c, 0.16);
    float luma = luminance(c);
    vec3 warmMid = vec3(0.045, 0.022, -0.030) * smoothstep(0.15, 0.85, luma);
    vec3 oliveShadow = vec3(0.010, 0.018, -0.015) * (1.0 - smoothstep(0.0, 0.40, luma));
    c = clamp(c + (warmMid + oliveShadow) * (1.0 - skinWeight * 0.5), 0.0, 1.0);
    c = adjustVibranceSaturation(c, 0.10, skinWeight);
  } else if (moodId < 3.5) {
    // 3: Clean Matte (MAT)
    c = mix(vec3(0.055), vec3(0.935), c);
    c = pow(max(c, vec3(0.0001)), vec3(0.96));
    c = adjustVibranceSaturation(c, -0.18, skinWeight);
  } else if (moodId < 4.5) {
    // 4: Golden (GLD)
    c = applySCurve(c, 0.12);
    float luma = luminance(c);
    vec3 goldTint = vec3(0.065, 0.035, -0.045) * smoothstep(0.10, 0.90, luma);
    vec3 warmShadow = vec3(0.025, 0.012, -0.018) * (1.0 - smoothstep(0.0, 0.45, luma));
    c = clamp(c + (goldTint + warmShadow) * (1.0 - skinWeight * 0.55), 0.0, 1.0);
    c = adjustVibranceSaturation(c, 0.16, skinWeight);
  } else {
    // 5: Noir (NOI)
    float mono = dot(c, vec3(0.33, 0.54, 0.13));
    mono = clamp(mono + skinWeight * 0.065, 0.0, 1.0);
    vec3 bw = applySCurve(vec3(mono), 0.42);
    c = bw;
  }

  return clamp(c, 0.0, 1.0);
}

void main() {
  vec2 safeRes = max(uResolution, vec2(1.0));
  vec2 uv = clamp(FlutterFragCoord().xy / safeRes, 0.0, 1.0);

  vec4 tex = texture(uTexture, uv);
  float alpha = max(tex.a, 0.0001);
  vec3 orig = clamp(tex.rgb / alpha, 0.0, 1.0);

  float skinMask = computeSkinMask(orig);
  float skinWeight = skinMask * clamp(uSkinProtect, 0.0, 1.0) * 0.55;

  // 1. Mood grading
  vec3 graded = applyMood(orig, uMoodId, skinWeight);

  // 2. 2D Pad Tone (Y+: airy/lift shadows, Y-: moody/kontras dalam)
  float tone = clamp(uTone, -1.0, 1.0);
  if (tone >= 0.0) {
    float luma = luminance(graded);
    graded = pow(max(graded, vec3(0.0001)), vec3(mix(1.0, 0.74, tone)));
    graded = clamp(graded + tone * 0.055 * (1.0 - luma), 0.0, 1.0);
  } else {
    float deep = -tone;
    graded = pow(max(graded, vec3(0.0001)), vec3(mix(1.0, 1.24, deep)));
    graded = applySCurve(graded, deep * 0.35);
  }

  // 3. 2D Pad Color (X+: rich/jenuh, X-: muted/pudar; di Noir menjadi split-toning)
  float color = clamp(uColor, -1.0, 1.0);
  if (uMoodId >= 4.5) {
    float luma = luminance(graded);
    float midMask = 1.0 - abs(luma * 2.0 - 1.0);
    vec3 coolSplit = vec3(-0.025, 0.0, 0.035);
    vec3 warmSplit = vec3(0.040, 0.020, -0.025);
    vec3 splitTint = color >= 0.0 ? warmSplit * color : coolSplit * (-color);
    graded = clamp(graded + splitTint * midMask, 0.0, 1.0);
  } else {
    graded = adjustVibranceSaturation(graded, color, skinWeight);
  }

  // 4. Palette Intensity
  vec3 styled = mix(orig, graded, clamp(uPalette, 0.0, 1.0));

  // 5. Resolution-independent Procedural Film Grain (berbasis skala referensi 1080.0)
  float grainStrength = clamp(uGrain, 0.0, 1.0);
  if (grainStrength > 0.001) {
    float aspect = safeRes.x / max(safeRes.y, 1.0);
    vec2 grainCoord = vec2(uv.x * aspect, uv.y) * 1080.0;
    float fine = hash12(floor(grainCoord)) - 0.5;
    float coarse = hash12(floor(grainCoord * 0.5) + vec2(17.0, 31.0)) - 0.5;
    float noise = fine * 0.68 + coarse * 0.32;
    float luma = luminance(styled);
    float midtoneWeight = clamp(4.0 * luma * (1.0 - luma), 0.18, 1.0);
    styled = clamp(styled + noise * (grainStrength * 0.11) * midtoneWeight, 0.0, 1.0);
  }

  fragColor = vec4(styled * tex.a, tex.a);
}
