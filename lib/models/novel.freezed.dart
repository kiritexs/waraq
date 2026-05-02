// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'novel.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Novel {

 int get id; String get sourceId; String get url; String get title; String? get author; String? get coverUrl; String? get description; String? get language; NovelStatus get status; List<String> get genres; bool get inLibrary; DateTime? get dateAdded; DateTime? get lastUpdateCheck; int get unreadCount; int? get lastReadChapterId; bool get isManga;
/// Create a copy of Novel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NovelCopyWith<Novel> get copyWith => _$NovelCopyWithImpl<Novel>(this as Novel, _$identity);

  /// Serializes this Novel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Novel&&(identical(other.id, id) || other.id == id)&&(identical(other.sourceId, sourceId) || other.sourceId == sourceId)&&(identical(other.url, url) || other.url == url)&&(identical(other.title, title) || other.title == title)&&(identical(other.author, author) || other.author == author)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.description, description) || other.description == description)&&(identical(other.language, language) || other.language == language)&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.genres, genres)&&(identical(other.inLibrary, inLibrary) || other.inLibrary == inLibrary)&&(identical(other.dateAdded, dateAdded) || other.dateAdded == dateAdded)&&(identical(other.lastUpdateCheck, lastUpdateCheck) || other.lastUpdateCheck == lastUpdateCheck)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastReadChapterId, lastReadChapterId) || other.lastReadChapterId == lastReadChapterId)&&(identical(other.isManga, isManga) || other.isManga == isManga));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,sourceId,url,title,author,coverUrl,description,language,status,const DeepCollectionEquality().hash(genres),inLibrary,dateAdded,lastUpdateCheck,unreadCount,lastReadChapterId,isManga);

@override
String toString() {
  return 'Novel(id: $id, sourceId: $sourceId, url: $url, title: $title, author: $author, coverUrl: $coverUrl, description: $description, language: $language, status: $status, genres: $genres, inLibrary: $inLibrary, dateAdded: $dateAdded, lastUpdateCheck: $lastUpdateCheck, unreadCount: $unreadCount, lastReadChapterId: $lastReadChapterId, isManga: $isManga)';
}


}

/// @nodoc
abstract mixin class $NovelCopyWith<$Res>  {
  factory $NovelCopyWith(Novel value, $Res Function(Novel) _then) = _$NovelCopyWithImpl;
@useResult
$Res call({
 int id, String sourceId, String url, String title, String? author, String? coverUrl, String? description, String? language, NovelStatus status, List<String> genres, bool inLibrary, DateTime? dateAdded, DateTime? lastUpdateCheck, int unreadCount, int? lastReadChapterId, bool isManga
});




}
/// @nodoc
class _$NovelCopyWithImpl<$Res>
    implements $NovelCopyWith<$Res> {
  _$NovelCopyWithImpl(this._self, this._then);

  final Novel _self;
  final $Res Function(Novel) _then;

/// Create a copy of Novel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? sourceId = null,Object? url = null,Object? title = null,Object? author = freezed,Object? coverUrl = freezed,Object? description = freezed,Object? language = freezed,Object? status = null,Object? genres = null,Object? inLibrary = null,Object? dateAdded = freezed,Object? lastUpdateCheck = freezed,Object? unreadCount = null,Object? lastReadChapterId = freezed,Object? isManga = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,sourceId: null == sourceId ? _self.sourceId : sourceId // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,author: freezed == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String?,coverUrl: freezed == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,language: freezed == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as NovelStatus,genres: null == genres ? _self.genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,inLibrary: null == inLibrary ? _self.inLibrary : inLibrary // ignore: cast_nullable_to_non_nullable
as bool,dateAdded: freezed == dateAdded ? _self.dateAdded : dateAdded // ignore: cast_nullable_to_non_nullable
as DateTime?,lastUpdateCheck: freezed == lastUpdateCheck ? _self.lastUpdateCheck : lastUpdateCheck // ignore: cast_nullable_to_non_nullable
as DateTime?,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastReadChapterId: freezed == lastReadChapterId ? _self.lastReadChapterId : lastReadChapterId // ignore: cast_nullable_to_non_nullable
as int?,isManga: null == isManga ? _self.isManga : isManga // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Novel].
extension NovelPatterns on Novel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Novel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Novel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Novel value)  $default,){
final _that = this;
switch (_that) {
case _Novel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Novel value)?  $default,){
final _that = this;
switch (_that) {
case _Novel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String sourceId,  String url,  String title,  String? author,  String? coverUrl,  String? description,  String? language,  NovelStatus status,  List<String> genres,  bool inLibrary,  DateTime? dateAdded,  DateTime? lastUpdateCheck,  int unreadCount,  int? lastReadChapterId,  bool isManga)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Novel() when $default != null:
return $default(_that.id,_that.sourceId,_that.url,_that.title,_that.author,_that.coverUrl,_that.description,_that.language,_that.status,_that.genres,_that.inLibrary,_that.dateAdded,_that.lastUpdateCheck,_that.unreadCount,_that.lastReadChapterId,_that.isManga);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String sourceId,  String url,  String title,  String? author,  String? coverUrl,  String? description,  String? language,  NovelStatus status,  List<String> genres,  bool inLibrary,  DateTime? dateAdded,  DateTime? lastUpdateCheck,  int unreadCount,  int? lastReadChapterId,  bool isManga)  $default,) {final _that = this;
switch (_that) {
case _Novel():
return $default(_that.id,_that.sourceId,_that.url,_that.title,_that.author,_that.coverUrl,_that.description,_that.language,_that.status,_that.genres,_that.inLibrary,_that.dateAdded,_that.lastUpdateCheck,_that.unreadCount,_that.lastReadChapterId,_that.isManga);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String sourceId,  String url,  String title,  String? author,  String? coverUrl,  String? description,  String? language,  NovelStatus status,  List<String> genres,  bool inLibrary,  DateTime? dateAdded,  DateTime? lastUpdateCheck,  int unreadCount,  int? lastReadChapterId,  bool isManga)?  $default,) {final _that = this;
switch (_that) {
case _Novel() when $default != null:
return $default(_that.id,_that.sourceId,_that.url,_that.title,_that.author,_that.coverUrl,_that.description,_that.language,_that.status,_that.genres,_that.inLibrary,_that.dateAdded,_that.lastUpdateCheck,_that.unreadCount,_that.lastReadChapterId,_that.isManga);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Novel implements Novel {
  const _Novel({required this.id, required this.sourceId, required this.url, required this.title, this.author, this.coverUrl, this.description, this.language, this.status = NovelStatus.unknown, final  List<String> genres = const <String>[], this.inLibrary = false, this.dateAdded, this.lastUpdateCheck, this.unreadCount = 0, this.lastReadChapterId, this.isManga = false}): _genres = genres;
  factory _Novel.fromJson(Map<String, dynamic> json) => _$NovelFromJson(json);

@override final  int id;
@override final  String sourceId;
@override final  String url;
@override final  String title;
@override final  String? author;
@override final  String? coverUrl;
@override final  String? description;
@override final  String? language;
@override@JsonKey() final  NovelStatus status;
 final  List<String> _genres;
@override@JsonKey() List<String> get genres {
  if (_genres is EqualUnmodifiableListView) return _genres;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genres);
}

@override@JsonKey() final  bool inLibrary;
@override final  DateTime? dateAdded;
@override final  DateTime? lastUpdateCheck;
@override@JsonKey() final  int unreadCount;
@override final  int? lastReadChapterId;
@override@JsonKey() final  bool isManga;

/// Create a copy of Novel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NovelCopyWith<_Novel> get copyWith => __$NovelCopyWithImpl<_Novel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NovelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Novel&&(identical(other.id, id) || other.id == id)&&(identical(other.sourceId, sourceId) || other.sourceId == sourceId)&&(identical(other.url, url) || other.url == url)&&(identical(other.title, title) || other.title == title)&&(identical(other.author, author) || other.author == author)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.description, description) || other.description == description)&&(identical(other.language, language) || other.language == language)&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other._genres, _genres)&&(identical(other.inLibrary, inLibrary) || other.inLibrary == inLibrary)&&(identical(other.dateAdded, dateAdded) || other.dateAdded == dateAdded)&&(identical(other.lastUpdateCheck, lastUpdateCheck) || other.lastUpdateCheck == lastUpdateCheck)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastReadChapterId, lastReadChapterId) || other.lastReadChapterId == lastReadChapterId)&&(identical(other.isManga, isManga) || other.isManga == isManga));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,sourceId,url,title,author,coverUrl,description,language,status,const DeepCollectionEquality().hash(_genres),inLibrary,dateAdded,lastUpdateCheck,unreadCount,lastReadChapterId,isManga);

@override
String toString() {
  return 'Novel(id: $id, sourceId: $sourceId, url: $url, title: $title, author: $author, coverUrl: $coverUrl, description: $description, language: $language, status: $status, genres: $genres, inLibrary: $inLibrary, dateAdded: $dateAdded, lastUpdateCheck: $lastUpdateCheck, unreadCount: $unreadCount, lastReadChapterId: $lastReadChapterId, isManga: $isManga)';
}


}

/// @nodoc
abstract mixin class _$NovelCopyWith<$Res> implements $NovelCopyWith<$Res> {
  factory _$NovelCopyWith(_Novel value, $Res Function(_Novel) _then) = __$NovelCopyWithImpl;
@override @useResult
$Res call({
 int id, String sourceId, String url, String title, String? author, String? coverUrl, String? description, String? language, NovelStatus status, List<String> genres, bool inLibrary, DateTime? dateAdded, DateTime? lastUpdateCheck, int unreadCount, int? lastReadChapterId, bool isManga
});




}
/// @nodoc
class __$NovelCopyWithImpl<$Res>
    implements _$NovelCopyWith<$Res> {
  __$NovelCopyWithImpl(this._self, this._then);

  final _Novel _self;
  final $Res Function(_Novel) _then;

/// Create a copy of Novel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? sourceId = null,Object? url = null,Object? title = null,Object? author = freezed,Object? coverUrl = freezed,Object? description = freezed,Object? language = freezed,Object? status = null,Object? genres = null,Object? inLibrary = null,Object? dateAdded = freezed,Object? lastUpdateCheck = freezed,Object? unreadCount = null,Object? lastReadChapterId = freezed,Object? isManga = null,}) {
  return _then(_Novel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,sourceId: null == sourceId ? _self.sourceId : sourceId // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,author: freezed == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String?,coverUrl: freezed == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,language: freezed == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as NovelStatus,genres: null == genres ? _self._genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,inLibrary: null == inLibrary ? _self.inLibrary : inLibrary // ignore: cast_nullable_to_non_nullable
as bool,dateAdded: freezed == dateAdded ? _self.dateAdded : dateAdded // ignore: cast_nullable_to_non_nullable
as DateTime?,lastUpdateCheck: freezed == lastUpdateCheck ? _self.lastUpdateCheck : lastUpdateCheck // ignore: cast_nullable_to_non_nullable
as DateTime?,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastReadChapterId: freezed == lastReadChapterId ? _self.lastReadChapterId : lastReadChapterId // ignore: cast_nullable_to_non_nullable
as int?,isManga: null == isManga ? _self.isManga : isManga // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
