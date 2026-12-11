import 'package:flutter/foundation.dart';

@immutable
class ZoomStop {
  const ZoomStop({
    required this.label,
    required this.zoomLevel,
    this.physicalBackIndex,
  });

  final String label;
  final double zoomLevel;
  final int? physicalBackIndex;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZoomStop &&
        other.label == label &&
        other.zoomLevel == zoomLevel &&
        other.physicalBackIndex == physicalBackIndex;
  }

  @override
  int get hashCode => Object.hash(label, zoomLevel, physicalBackIndex);
}

/// Menghasilkan variasi tombol zoom berdasarkan lensa fisik dan rentang zoom kamera.
List<ZoomStop> buildZoomStops({
  required double minZoom,
  required double maxZoom,
  required int backCameraCount,
  int frontCameraCount = 1,
  required bool isFrontCamera,
}) {
  final String wideLabel =
      minZoom <= 0.55 ? '0.5x' : '${minZoom.toStringAsFixed(1)}x';

  if (isFrontCamera) {
    if (frontCameraCount > 1) {
      final stops = <ZoomStop>[
        minZoom < 0.85
            ? ZoomStop(label: wideLabel, zoomLevel: minZoom, physicalBackIndex: 0)
            : const ZoomStop(label: '0.6x', zoomLevel: 1.0, physicalBackIndex: 1),
        const ZoomStop(label: '1x', zoomLevel: 1.0, physicalBackIndex: 0),
      ];
      if (maxZoom >= 2.0) {
        stops.add(
          const ZoomStop(label: '2x', zoomLevel: 2.0, physicalBackIndex: 0),
        );
      }
      return stops;
    }

    if (minZoom < 0.85) {
      return <ZoomStop>[
        ZoomStop(label: wideLabel, zoomLevel: minZoom),
        const ZoomStop(label: '1x', zoomLevel: 1.0),
      ];
    }
    return const <ZoomStop>[
      ZoomStop(label: '1x', zoomLevel: 1.0),
    ];
  }

  if (backCameraCount > 1) {
    final stops = <ZoomStop>[
      minZoom < 0.85
          ? ZoomStop(label: wideLabel, zoomLevel: minZoom, physicalBackIndex: 0)
          : const ZoomStop(label: '0.6x', zoomLevel: 1.0, physicalBackIndex: 1),
      const ZoomStop(label: '1x', zoomLevel: 1.0, physicalBackIndex: 0),
    ];

    if (maxZoom >= 2.0) {
      stops.add(
        const ZoomStop(label: '2x', zoomLevel: 2.0, physicalBackIndex: 0),
      );
    }

    if (backCameraCount >= 3 && maxZoom < 4.0) {
      stops.add(
        const ZoomStop(label: '3x', zoomLevel: 1.0, physicalBackIndex: 2),
      );
    } else if (maxZoom >= 4.0) {
      stops.add(
        const ZoomStop(label: '3x', zoomLevel: 3.0, physicalBackIndex: 0),
      );
    }

    if (maxZoom >= 6.0) {
      stops.add(
        const ZoomStop(label: '5x', zoomLevel: 5.0, physicalBackIndex: 0),
      );
    }

    return stops;
  }

  // Kamera tunggal: jika hanya mendukung 0.5x/0.6x, tambahkan 1x saja.
  if (minZoom < 0.85) {
    return <ZoomStop>[
      ZoomStop(label: wideLabel, zoomLevel: minZoom, physicalBackIndex: 0),
      const ZoomStop(label: '1x', zoomLevel: 1.0, physicalBackIndex: 0),
    ];
  }

  if (maxZoom >= 2.0) {
    return const <ZoomStop>[
      ZoomStop(label: '1x', zoomLevel: 1.0, physicalBackIndex: 0),
      ZoomStop(label: '2x', zoomLevel: 2.0, physicalBackIndex: 0),
    ];
  }

  return const <ZoomStop>[
    ZoomStop(label: '1x', zoomLevel: 1.0, physicalBackIndex: 0),
  ];
}
