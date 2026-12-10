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
  required bool isFrontCamera,
}) {
  if (isFrontCamera) {
    if (minZoom < 0.85) {
      final wideLabel = minZoom <= 0.55 ? '0.5x' : '${minZoom.toStringAsFixed(1)}x';
      return <ZoomStop>[
        ZoomStop(label: wideLabel, zoomLevel: minZoom),
        const ZoomStop(label: '1x', zoomLevel: 1.0),
      ];
    }
    return const <ZoomStop>[
      ZoomStop(label: '1x', zoomLevel: 1.0),
    ];
  }

  final stops = <ZoomStop>[];
  final hasPhysicalExtra = backCameraCount >= 2;

  if (minZoom < 0.85) {
    final wideLabel = minZoom <= 0.55 ? '0.5x' : '${minZoom.toStringAsFixed(1)}x';
    stops.add(
      ZoomStop(
        label: wideLabel,
        zoomLevel: minZoom,
        physicalBackIndex: 0,
      ),
    );
  } else if (hasPhysicalExtra) {
    stops.add(
      const ZoomStop(
        label: '0.6x',
        zoomLevel: 1.0,
        physicalBackIndex: 1,
      ),
    );
  }

  stops.add(
    const ZoomStop(
      label: '1x',
      zoomLevel: 1.0,
      physicalBackIndex: 0,
    ),
  );

  if (maxZoom >= 2.0) {
    stops.add(
      const ZoomStop(
        label: '2x',
        zoomLevel: 2.0,
        physicalBackIndex: 0,
      ),
    );
  }

  if (backCameraCount >= 3 && maxZoom < 4.0) {
    stops.add(
      const ZoomStop(
        label: '3x',
        zoomLevel: 1.0,
        physicalBackIndex: 2,
      ),
    );
  } else if (maxZoom >= 4.0 && (minZoom < 0.85 || backCameraCount >= 2)) {
    stops.add(
      const ZoomStop(
        label: '3x',
        zoomLevel: 3.0,
        physicalBackIndex: 0,
      ),
    );
  }

  if (maxZoom >= 6.0 && (minZoom < 0.85 || backCameraCount >= 2)) {
    stops.add(
      const ZoomStop(
        label: '5x',
        zoomLevel: 5.0,
        physicalBackIndex: 0,
      ),
    );
  }

  return stops;
}
