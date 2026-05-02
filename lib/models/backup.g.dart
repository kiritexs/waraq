// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Backup _$BackupFromJson(Map<String, dynamic> json) => _Backup(
  schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
  createdAt: DateTime.parse(json['createdAt'] as String),
  appVersion: json['appVersion'] as String,
  novels:
      (json['novels'] as List<dynamic>?)
          ?.map((e) => Novel.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <Novel>[],
  chapters:
      (json['chapters'] as List<dynamic>?)
          ?.map((e) => Chapter.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <Chapter>[],
  plugins:
      (json['plugins'] as List<dynamic>?)
          ?.map((e) => BackupPluginRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <BackupPluginRef>[],
  categories:
      (json['categories'] as List<dynamic>?)
          ?.map((e) => BackupCategory.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <BackupCategory>[],
  settings:
      (json['settings'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const <String, String>{},
);

Map<String, dynamic> _$BackupToJson(_Backup instance) => <String, dynamic>{
  'schemaVersion': instance.schemaVersion,
  'createdAt': instance.createdAt.toIso8601String(),
  'appVersion': instance.appVersion,
  'novels': instance.novels,
  'chapters': instance.chapters,
  'plugins': instance.plugins,
  'categories': instance.categories,
  'settings': instance.settings,
};

_BackupPluginRef _$BackupPluginRefFromJson(Map<String, dynamic> json) =>
    _BackupPluginRef(
      id: json['id'] as String,
      repoUrl: json['repoUrl'] as String,
      version: json['version'] as String,
    );

Map<String, dynamic> _$BackupPluginRefToJson(_BackupPluginRef instance) =>
    <String, dynamic>{
      'id': instance.id,
      'repoUrl': instance.repoUrl,
      'version': instance.version,
    };

_BackupCategory _$BackupCategoryFromJson(Map<String, dynamic> json) =>
    _BackupCategory(
      name: json['name'] as String,
      sortOrder: (json['sortOrder'] as num).toInt(),
    );

Map<String, dynamic> _$BackupCategoryToJson(_BackupCategory instance) =>
    <String, dynamic>{'name': instance.name, 'sortOrder': instance.sortOrder};
