// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plugin_manifest.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PluginManifest _$PluginManifestFromJson(Map<String, dynamic> json) =>
    _PluginManifest(
      schema: (json['schema'] as num?)?.toInt() ?? 1,
      repo: PluginRepoInfo.fromJson(json['repo'] as Map<String, dynamic>),
      plugins:
          (json['plugins'] as List<dynamic>?)
              ?.map(
                (e) => PluginManifestEntry.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const <PluginManifestEntry>[],
    );

Map<String, dynamic> _$PluginManifestToJson(_PluginManifest instance) =>
    <String, dynamic>{
      'schema': instance.schema,
      'repo': instance.repo,
      'plugins': instance.plugins,
    };

_PluginRepoInfo _$PluginRepoInfoFromJson(Map<String, dynamic> json) =>
    _PluginRepoInfo(
      name: json['name'] as String,
      url: json['url'] as String,
      maintainer: json['maintainer'] as String?,
    );

Map<String, dynamic> _$PluginRepoInfoToJson(_PluginRepoInfo instance) =>
    <String, dynamic>{
      'name': instance.name,
      'url': instance.url,
      'maintainer': instance.maintainer,
    };

_PluginManifestEntry _$PluginManifestEntryFromJson(Map<String, dynamic> json) =>
    _PluginManifestEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as String,
      language: json['language'] as String,
      nsfw: json['nsfw'] as bool? ?? false,
      iconUrl: json['iconUrl'] as String?,
      codeUrl: json['codeUrl'] as String,
      checksum: json['checksum'] as String,
      minAppVersion: json['minAppVersion'] as String,
      description: json['description'] as String?,
    );

Map<String, dynamic> _$PluginManifestEntryToJson(
  _PluginManifestEntry instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'version': instance.version,
  'language': instance.language,
  'nsfw': instance.nsfw,
  'iconUrl': instance.iconUrl,
  'codeUrl': instance.codeUrl,
  'checksum': instance.checksum,
  'minAppVersion': instance.minAppVersion,
  'description': instance.description,
};
