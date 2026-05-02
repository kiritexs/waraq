// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chapter.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Chapter _$ChapterFromJson(Map<String, dynamic> json) => _Chapter(
  id: (json['id'] as num).toInt(),
  novelId: (json['novelId'] as num).toInt(),
  url: json['url'] as String,
  name: json['name'] as String,
  chapterNumber: (json['chapterNumber'] as num?)?.toDouble(),
  dateUpload: json['dateUpload'] == null
      ? null
      : DateTime.parse(json['dateUpload'] as String),
  isRead: json['isRead'] as bool? ?? false,
  isBookmarked: json['isBookmarked'] as bool? ?? false,
  scrollPosition: (json['scrollPosition'] as num?)?.toDouble() ?? 0.0,
  lastReadAt: json['lastReadAt'] == null
      ? null
      : DateTime.parse(json['lastReadAt'] as String),
  sourceOrder: (json['sourceOrder'] as num?)?.toInt(),
);

Map<String, dynamic> _$ChapterToJson(_Chapter instance) => <String, dynamic>{
  'id': instance.id,
  'novelId': instance.novelId,
  'url': instance.url,
  'name': instance.name,
  'chapterNumber': instance.chapterNumber,
  'dateUpload': instance.dateUpload?.toIso8601String(),
  'isRead': instance.isRead,
  'isBookmarked': instance.isBookmarked,
  'scrollPosition': instance.scrollPosition,
  'lastReadAt': instance.lastReadAt?.toIso8601String(),
  'sourceOrder': instance.sourceOrder,
};
