// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plugin.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Plugin _$PluginFromJson(Map<String, dynamic> json) => _Plugin(
  id: json['id'] as String,
  name: json['name'] as String,
  language: json['language'] as String,
  version: json['version'] as String,
  repoUrl: json['repoUrl'] as String,
  jsCode: json['jsCode'] as String,
  iconPath: json['iconPath'] as String?,
  isNsfw: json['isNsfw'] as bool? ?? false,
  installedAt: json['installedAt'] == null
      ? null
      : DateTime.parse(json['installedAt'] as String),
  enabled: json['enabled'] as bool? ?? true,
);

Map<String, dynamic> _$PluginToJson(_Plugin instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'language': instance.language,
  'version': instance.version,
  'repoUrl': instance.repoUrl,
  'jsCode': instance.jsCode,
  'iconPath': instance.iconPath,
  'isNsfw': instance.isNsfw,
  'installedAt': instance.installedAt?.toIso8601String(),
  'enabled': instance.enabled,
};
