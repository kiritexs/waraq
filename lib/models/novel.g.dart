// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'novel.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Novel _$NovelFromJson(Map<String, dynamic> json) => _Novel(
  id: (json['id'] as num).toInt(),
  sourceId: json['sourceId'] as String,
  url: json['url'] as String,
  title: json['title'] as String,
  author: json['author'] as String?,
  coverUrl: json['coverUrl'] as String?,
  description: json['description'] as String?,
  language: json['language'] as String?,
  status:
      $enumDecodeNullable(_$NovelStatusEnumMap, json['status']) ??
      NovelStatus.unknown,
  genres:
      (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  inLibrary: json['inLibrary'] as bool? ?? false,
  dateAdded: json['dateAdded'] == null
      ? null
      : DateTime.parse(json['dateAdded'] as String),
  lastUpdateCheck: json['lastUpdateCheck'] == null
      ? null
      : DateTime.parse(json['lastUpdateCheck'] as String),
  unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
  lastReadChapterId: (json['lastReadChapterId'] as num?)?.toInt(),
  isManga: json['isManga'] as bool? ?? false,
);

Map<String, dynamic> _$NovelToJson(_Novel instance) => <String, dynamic>{
  'id': instance.id,
  'sourceId': instance.sourceId,
  'url': instance.url,
  'title': instance.title,
  'author': instance.author,
  'coverUrl': instance.coverUrl,
  'description': instance.description,
  'language': instance.language,
  'status': _$NovelStatusEnumMap[instance.status]!,
  'genres': instance.genres,
  'inLibrary': instance.inLibrary,
  'dateAdded': instance.dateAdded?.toIso8601String(),
  'lastUpdateCheck': instance.lastUpdateCheck?.toIso8601String(),
  'unreadCount': instance.unreadCount,
  'lastReadChapterId': instance.lastReadChapterId,
  'isManga': instance.isManga,
};

const _$NovelStatusEnumMap = {
  NovelStatus.ongoing: 'ongoing',
  NovelStatus.completed: 'completed',
  NovelStatus.hiatus: 'hiatus',
  NovelStatus.unknown: 'unknown',
};
