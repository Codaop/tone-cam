import 'package:flutter/foundation.dart';
import 'package:tonecam/models/style_params.dart';

@immutable
class SavedRecipe {
  const SavedRecipe({
    required this.id,
    required this.name,
    required this.params,
    required this.createdAt,
  });

  final String id;
  final String name;
  final StyleParams params;
  final DateTime createdAt;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'params': params.toJson(),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory SavedRecipe.fromJson(Map<String, dynamic> json) {
    final paramsJson = json['params'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final createdRaw = json['createdAt'] as String? ?? '';
    return SavedRecipe(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Custom Recipe',
      params: StyleParams.fromJson(paramsJson),
      createdAt: DateTime.tryParse(createdRaw) ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SavedRecipe &&
        other.id == id &&
        other.name == name &&
        other.params == params &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(id, name, params, createdAt);
}
