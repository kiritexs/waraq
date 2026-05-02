// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'download.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Download _$DownloadFromJson(Map<String, dynamic> json) => _Download(
  id: (json['id'] as num).toInt(),
  chapterId: (json['chapterId'] as num).toInt(),
  status: $enumDecode(_$DownloadStatusEnumMap, json['status']),
  localPath: json['localPath'] as String?,
  error: json['error'] as String?,
  attempts: (json['attempts'] as num?)?.toInt() ?? 0,
  queuedAt: json['queuedAt'] == null
      ? null
      : DateTime.parse(json['queuedAt'] as String),
  completedAt: json['completedAt'] == null
      ? null
      : DateTime.parse(json['completedAt'] as String),
);

Map<String, dynamic> _$DownloadToJson(_Download instance) => <String, dynamic>{
  'id': instance.id,
  'chapterId': instance.chapterId,
  'status': _$DownloadStatusEnumMap[instance.status]!,
  'localPath': instance.localPath,
  'error': instance.error,
  'attempts': instance.attempts,
  'queuedAt': instance.queuedAt?.toIso8601String(),
  'completedAt': instance.completedAt?.toIso8601String(),
};

const _$DownloadStatusEnumMap = {
  DownloadStatus.queued: 'queued',
  DownloadStatus.downloading: 'downloading',
  DownloadStatus.done: 'done',
  DownloadStatus.failed: 'failed',
  DownloadStatus.cancelled: 'cancelled',
};
