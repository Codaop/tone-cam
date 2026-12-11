import 'package:flutter/foundation.dart';
import 'package:tonecam/models/export_options.dart';
import 'package:tonecam/models/style_params.dart';

@immutable
class AppPreferences {
  const AppPreferences({
    this.lastStyleParams = StyleParams.defaults,
    this.reviewDurationMs = 3000,
    this.shutterTimerSeconds = 0,
    this.showGrid = false,
    this.autoApplyStyleOnCapture = true,
    this.enableWhiteBorder = false,
    this.enableWatermark = true,
    this.defaultExportMode = ExportResolutionMode.socialSharp,
  });

  final StyleParams lastStyleParams;
  final int reviewDurationMs;
  final int shutterTimerSeconds;
  final bool showGrid;
  final bool autoApplyStyleOnCapture;
  final bool enableWhiteBorder;
  final bool enableWatermark;
  final ExportResolutionMode defaultExportMode;

  AppPreferences copyWith({
    StyleParams? lastStyleParams,
    int? reviewDurationMs,
    int? shutterTimerSeconds,
    bool? showGrid,
    bool? autoApplyStyleOnCapture,
    bool? enableWhiteBorder,
    bool? enableWatermark,
    ExportResolutionMode? defaultExportMode,
  }) {
    return AppPreferences(
      lastStyleParams: lastStyleParams ?? this.lastStyleParams,
      reviewDurationMs: reviewDurationMs ?? this.reviewDurationMs,
      shutterTimerSeconds: shutterTimerSeconds ?? this.shutterTimerSeconds,
      showGrid: showGrid ?? this.showGrid,
      autoApplyStyleOnCapture:
          autoApplyStyleOnCapture ?? this.autoApplyStyleOnCapture,
      enableWhiteBorder: enableWhiteBorder ?? this.enableWhiteBorder,
      enableWatermark: enableWatermark ?? this.enableWatermark,
      defaultExportMode: defaultExportMode ?? this.defaultExportMode,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'lastStyleParams': lastStyleParams.toJson(),
      'reviewDurationMs': reviewDurationMs,
      'shutterTimerSeconds': shutterTimerSeconds,
      'showGrid': showGrid,
      'autoApplyStyleOnCapture': autoApplyStyleOnCapture,
      'enableWhiteBorder': enableWhiteBorder,
      'enableWatermark': enableWatermark,
      'defaultExportMode': defaultExportMode.name,
    };
  }

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final styleJson = json['lastStyleParams'] as Map<String, dynamic>?;
    final rawTimer = json['shutterTimerSeconds'] as int? ?? 0;
    final safeTimer = (rawTimer == 3 || rawTimer == 10) ? rawTimer : 0;
    return AppPreferences(
      lastStyleParams: styleJson != null
          ? StyleParams.fromJson(styleJson)
          : StyleParams.defaults,
      reviewDurationMs: json['reviewDurationMs'] as int? ?? 3000,
      shutterTimerSeconds: safeTimer,
      showGrid: json['showGrid'] as bool? ?? false,
      autoApplyStyleOnCapture: json['autoApplyStyleOnCapture'] as bool? ?? true,
      enableWhiteBorder: json['enableWhiteBorder'] as bool? ?? false,
      enableWatermark: json['enableWatermark'] as bool? ?? true,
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
        other.shutterTimerSeconds == shutterTimerSeconds &&
        other.showGrid == showGrid &&
        other.autoApplyStyleOnCapture == autoApplyStyleOnCapture &&
        other.enableWhiteBorder == enableWhiteBorder &&
        other.enableWatermark == enableWatermark &&
        other.defaultExportMode == defaultExportMode;
  }

  @override
  int get hashCode => Object.hash(
        lastStyleParams,
        reviewDurationMs,
        shutterTimerSeconds,
        showGrid,
        autoApplyStyleOnCapture,
        enableWhiteBorder,
        enableWatermark,
        defaultExportMode,
      );
}
