# ToneCam (Fase 1 — MVP Editor + Grain + Dual-Mode Export)

Aplikasi editor foto dan kamera minimalis **100% offline** berbasis **Flutter Impeller** dan **GLSL Fragment Shader** (`shaders/photo_style.frag`).

## Fitur Fase 1
- **Single GLSL Pipeline:** `shaders/photo_style.frag` dengan 6 Mood (`Natural`, `Dramatic`, `Warm Analog`, `Clean Matte`, `Golden`, `Noir`), kontrol 2D Tone & Color, Palette Intensity, Resolution-Independent Film Grain, dan Skin Guard (toggleable).
- **Shutter-First Expandable Bottom Deck:** Tombol ekspor/simpan utama di tengah dengan Mini 2D Pad di kanan; ketuk untuk mengembang ke tengah bersama Palette Slider.
- **Shareable Color Recipe & Custom Saved Recipes:** Ekspor/impor kode resep teks pendek (`DRM|T-53|C98|P96|G15`) serta penyimpanan resep favorit secara lokal.
- **Dual-Mode Offscreen Export & Framing:** Mode **Social Sharp (`1080px`)** dan **Full Resolution (`<= 4096px`)** dalam JPEG `95%` dengan opsi rasio (`Original`, `4:5`, `9:16`), `Fit`/`Crop`, dan bingkai putih minimalis.

## Perintah Build & Test
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Workflow GitHub Actions tersedia di `.github/workflows/android-ci.yml` untuk menjalankan `analyze`, `test`, dan build APK Android secara otomatis.
