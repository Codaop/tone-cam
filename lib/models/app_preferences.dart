import 'package:flutter/foundation.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';

@immutable
class AppPreferences {
  const AppPreferences({
    this.lastStyleParams = StyleParams.defaults,
    this.reviewDurationMs = 2000,
    this.showGrid = false,
    this.autoApplyStyleOnCapture = true,
    this.defaultExportMode = ExportResolutionMode.socialSharp,
  });

  final StyleParams lastStyleParams;
  final int reviewDurationMs;
  final bool showGrid;
  final bool autoApplyStyleOnCapture;
  final ExportResolutionMode defaultExportMode;

  AppPreferences copyWith({
    StyleParams? lastStyleParams,
    int? reviewDurationMs,
    bool? showGrid,
    bool? autoApplyStyleOnCapture,
    ExportResolutionMode? defaultExportMode,
  }) {
    return AppPreferences(
      lastStyleParams: lastStyleParams ?? this.lastStyleParams,
      reviewDurationMs: reviewDurationMs ?? this.reviewDurationMs,
      showGrid: showGrid ?? this.showGrid,
      autoApplyStyleOnCapture:
          autoApplyStyleOnCapture ?? this.autoApplyStyleOnCapture,
      defaultExportMode: defaultExportMode ?? this.defaultExportMode,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lastStyleParams': lastStyleParams.toJson(),
      'reviewDurationMs': reviewDurationMs,
      'showGrid': showGrid,
      'autoApplyStyleOnCapture': autoApplyStyleOnCapture,
      'defaultExportMode': defaultExportMode.name,
    };
  }

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final styleJson = json['lastStyleParams'] as Map<String, dynamic>?;
    return AppPreferences(
      lastStyleParams: styleJson != null
          ? StyleParams.fromJson(styleJson)
          : StyleParams.defaults,
      reviewDurationMs: json['reviewDurationMs'] as int? ?? 2000,
      showGrid: json['showGrid'] as bool? ?? false,
      autoApplyStyleOnCapture: json['autoApplyStyleOnCapture'] as bool? ?? true,
      defaultExportMode: ExportResolutionMode.fromName(
        json['defaultExportMode'] as String?,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppPreferences &&
        other.lastStyleParams == lastStyleParams &&
        other.reviewDurationMs == reviewDurationMs &&
        other.showGrid == showGrid &&
        other.autoApplyStyleOnCapture == autoApplyStyleOnCapture &&
        other.defaultExportMode == defaultExportMode;
  }

  @override
  int get hashCode => Object.hash(
        lastStyleParams,
        reviewDurationMs,
        showGrid,
        autoApplyStyleOnCapture,
        defaultExportMode,
      );
}
