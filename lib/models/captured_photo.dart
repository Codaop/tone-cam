import 'package:flutter/foundation.dart';

@immutable
class CapturedPhoto {
  const CapturedPhoto({
    required this.id,
    required this.filePath,
    required this.capturedAt,
    required this.recipeCode,
  });

  final String id;
  final String filePath;
  final DateTime capturedAt;
  final String recipeCode;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'filePath': filePath,
      'capturedAt': capturedAt.toIso8601String(),
      'recipeCode': recipeCode,
    };
  }

  factory CapturedPhoto.fromJson(Map<String, dynamic> json) {
    final capturedRaw = json['capturedAt'] as String? ?? '';
    return CapturedPhoto(
      id: json['id'] as String? ?? '',
      filePath: json['filePath'] as String? ?? '',
      capturedAt:
          DateTime.tryParse(capturedRaw) ?? DateTime.fromMillisecondsSinceEpoch(0),
      recipeCode: json['recipeCode'] as String? ?? 'NAT|T0|C0|P100|G0',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CapturedPhoto &&
        other.id == id &&
        other.filePath == filePath &&
        other.capturedAt == capturedAt &&
        other.recipeCode == recipeCode;
  }

  @override
  int get hashCode => Object.hash(id, filePath, capturedAt, recipeCode);
}
