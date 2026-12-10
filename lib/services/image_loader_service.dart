import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

class ImageLoaderService {
  ImageLoaderService._();

  static const int maxPreviewDimension = 2048;
  static const int maxExportDimension = 4096;

  static Future<ui.Image> decodePreview(Uint8List bytes) {
    return _decodeWithMaxSide(bytes, maxPreviewDimension);
  }

  static Future<ui.Image> decodeExportSource(Uint8List bytes) {
    return _decodeWithMaxSide(bytes, maxExportDimension);
  }

  /// Membaca dimensi sumber ekspor asli (terbatas aman di 4096px) tanpa decode penuh.
  static Future<ui.Size> readExportDimensions(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final srcWidth = descriptor.width;
        final srcHeight = descriptor.height;
        if (srcWidth <= 0 || srcHeight <= 0) {
          throw StateError('Dimensi gambar tidak valid.');
        }

        final maxSide = math.max(srcWidth, srcHeight);
        if (maxSide <= maxExportDimension) {
          return ui.Size(srcWidth.toDouble(), srcHeight.toDouble());
        }

        final scale = maxExportDimension / maxSide;
        return ui.Size(
          (srcWidth * scale).roundToDouble(),
          (srcHeight * scale).roundToDouble(),
        );
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  static Future<ui.Image> _decodeWithMaxSide(
    Uint8List bytes,
    int maxDimension,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final srcWidth = descriptor.width;
        final srcHeight = descriptor.height;
        if (srcWidth <= 0 || srcHeight <= 0) {
          throw StateError('Dimensi gambar tidak valid.');
        }

        final maxSide = math.max(srcWidth, srcHeight);
        int? targetWidth;
        int? targetHeight;
        if (maxSide > maxDimension) {
          if (srcWidth >= srcHeight) {
            targetWidth = maxDimension;
          } else {
            targetHeight = maxDimension;
          }
        }

        final codec = await descriptor.instantiateCodec(
          targetWidth: targetWidth,
          targetHeight: targetHeight,
        );
        try {
          final frame = await codec.getNextFrame();
          return frame.image;
        } finally {
          codec.dispose();
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }
}
