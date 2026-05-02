// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'plugin_manifest.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PluginManifest {

 int get schema; PluginRepoInfo get repo; List<PluginManifestEntry> get plugins;
/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginManifestCopyWith<PluginManifest> get copyWith => _$PluginManifestCopyWithImpl<PluginManifest>(this as PluginManifest, _$identity);

  /// Serializes this PluginManifest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginManifest&&(identical(other.schema, schema) || other.schema == schema)&&(identical(other.repo, repo) || other.repo == repo)&&const DeepCollectionEquality().equals(other.plugins, plugins));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,schema,repo,const DeepCollectionEquality().hash(plugins));

@override
String toString() {
  return 'PluginManifest(schema: $schema, repo: $repo, plugins: $plugins)';
}


}

/// @nodoc
abstract mixin class $PluginManifestCopyWith<$Res>  {
  factory $PluginManifestCopyWith(PluginManifest value, $Res Function(PluginManifest) _then) = _$PluginManifestCopyWithImpl;
@useResult
$Res call({
 int schema, PluginRepoInfo repo, List<PluginManifestEntry> plugins
});


$PluginRepoInfoCopyWith<$Res> get repo;

}
/// @nodoc
class _$PluginManifestCopyWithImpl<$Res>
    implements $PluginManifestCopyWith<$Res> {
  _$PluginManifestCopyWithImpl(this._self, this._then);

  final PluginManifest _self;
  final $Res Function(PluginManifest) _then;

/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? schema = null,Object? repo = null,Object? plugins = null,}) {
  return _then(_self.copyWith(
schema: null == schema ? _self.schema : schema // ignore: cast_nullable_to_non_nullable
as int,repo: null == repo ? _self.repo : repo // ignore: cast_nullable_to_non_nullable
as PluginRepoInfo,plugins: null == plugins ? _self.plugins : plugins // ignore: cast_nullable_to_non_nullable
as List<PluginManifestEntry>,
  ));
}
/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PluginRepoInfoCopyWith<$Res> get repo {
  
  return $PluginRepoInfoCopyWith<$Res>(_self.repo, (value) {
    return _then(_self.copyWith(repo: value));
  });
}
}


/// Adds pattern-matching-related methods to [PluginManifest].
extension PluginManifestPatterns on PluginManifest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PluginManifest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PluginManifest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PluginManifest value)  $default,){
final _that = this;
switch (_that) {
case _PluginManifest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PluginManifest value)?  $default,){
final _that = this;
switch (_that) {
case _PluginManifest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int schema,  PluginRepoInfo repo,  List<PluginManifestEntry> plugins)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PluginManifest() when $default != null:
return $default(_that.schema,_that.repo,_that.plugins);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int schema,  PluginRepoInfo repo,  List<PluginManifestEntry> plugins)  $default,) {final _that = this;
switch (_that) {
case _PluginManifest():
return $default(_that.schema,_that.repo,_that.plugins);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int schema,  PluginRepoInfo repo,  List<PluginManifestEntry> plugins)?  $default,) {final _that = this;
switch (_that) {
case _PluginManifest() when $default != null:
return $default(_that.schema,_that.repo,_that.plugins);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PluginManifest implements PluginManifest {
  const _PluginManifest({this.schema = 1, required this.repo, final  List<PluginManifestEntry> plugins = const <PluginManifestEntry>[]}): _plugins = plugins;
  factory _PluginManifest.fromJson(Map<String, dynamic> json) => _$PluginManifestFromJson(json);

@override@JsonKey() final  int schema;
@override final  PluginRepoInfo repo;
 final  List<PluginManifestEntry> _plugins;
@override@JsonKey() List<PluginManifestEntry> get plugins {
  if (_plugins is EqualUnmodifiableListView) return _plugins;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_plugins);
}


/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PluginManifestCopyWith<_PluginManifest> get copyWith => __$PluginManifestCopyWithImpl<_PluginManifest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PluginManifestToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PluginManifest&&(identical(other.schema, schema) || other.schema == schema)&&(identical(other.repo, repo) || other.repo == repo)&&const DeepCollectionEquality().equals(other._plugins, _plugins));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,schema,repo,const DeepCollectionEquality().hash(_plugins));

@override
String toString() {
  return 'PluginManifest(schema: $schema, repo: $repo, plugins: $plugins)';
}


}

/// @nodoc
abstract mixin class _$PluginManifestCopyWith<$Res> implements $PluginManifestCopyWith<$Res> {
  factory _$PluginManifestCopyWith(_PluginManifest value, $Res Function(_PluginManifest) _then) = __$PluginManifestCopyWithImpl;
@override @useResult
$Res call({
 int schema, PluginRepoInfo repo, List<PluginManifestEntry> plugins
});


@override $PluginRepoInfoCopyWith<$Res> get repo;

}
/// @nodoc
class __$PluginManifestCopyWithImpl<$Res>
    implements _$PluginManifestCopyWith<$Res> {
  __$PluginManifestCopyWithImpl(this._self, this._then);

  final _PluginManifest _self;
  final $Res Function(_PluginManifest) _then;

/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? schema = null,Object? repo = null,Object? plugins = null,}) {
  return _then(_PluginManifest(
schema: null == schema ? _self.schema : schema // ignore: cast_nullable_to_non_nullable
as int,repo: null == repo ? _self.repo : repo // ignore: cast_nullable_to_non_nullable
as PluginRepoInfo,plugins: null == plugins ? _self._plugins : plugins // ignore: cast_nullable_to_non_nullable
as List<PluginManifestEntry>,
  ));
}

/// Create a copy of PluginManifest
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PluginRepoInfoCopyWith<$Res> get repo {
  
  return $PluginRepoInfoCopyWith<$Res>(_self.repo, (value) {
    return _then(_self.copyWith(repo: value));
  });
}
}


/// @nodoc
mixin _$PluginRepoInfo {

 String get name; String get url; String? get maintainer;
/// Create a copy of PluginRepoInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginRepoInfoCopyWith<PluginRepoInfo> get copyWith => _$PluginRepoInfoCopyWithImpl<PluginRepoInfo>(this as PluginRepoInfo, _$identity);

  /// Serializes this PluginRepoInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginRepoInfo&&(identical(other.name, name) || other.name == name)&&(identical(other.url, url) || other.url == url)&&(identical(other.maintainer, maintainer) || other.maintainer == maintainer));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,url,maintainer);

@override
String toString() {
  return 'PluginRepoInfo(name: $name, url: $url, maintainer: $maintainer)';
}


}

/// @nodoc
abstract mixin class $PluginRepoInfoCopyWith<$Res>  {
  factory $PluginRepoInfoCopyWith(PluginRepoInfo value, $Res Function(PluginRepoInfo) _then) = _$PluginRepoInfoCopyWithImpl;
@useResult
$Res call({
 String name, String url, String? maintainer
});




}
/// @nodoc
class _$PluginRepoInfoCopyWithImpl<$Res>
    implements $PluginRepoInfoCopyWith<$Res> {
  _$PluginRepoInfoCopyWithImpl(this._self, this._then);

  final PluginRepoInfo _self;
  final $Res Function(PluginRepoInfo) _then;

/// Create a copy of PluginRepoInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? url = null,Object? maintainer = freezed,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,maintainer: freezed == maintainer ? _self.maintainer : maintainer // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PluginRepoInfo].
extension PluginRepoInfoPatterns on PluginRepoInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PluginRepoInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PluginRepoInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PluginRepoInfo value)  $default,){
final _that = this;
switch (_that) {
case _PluginRepoInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PluginRepoInfo value)?  $default,){
final _that = this;
switch (_that) {
case _PluginRepoInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String url,  String? maintainer)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PluginRepoInfo() when $default != null:
return $default(_that.name,_that.url,_that.maintainer);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String url,  String? maintainer)  $default,) {final _that = this;
switch (_that) {
case _PluginRepoInfo():
return $default(_that.name,_that.url,_that.maintainer);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String url,  String? maintainer)?  $default,) {final _that = this;
switch (_that) {
case _PluginRepoInfo() when $default != null:
return $default(_that.name,_that.url,_that.maintainer);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PluginRepoInfo implements PluginRepoInfo {
  const _PluginRepoInfo({required this.name, required this.url, this.maintainer});
  factory _PluginRepoInfo.fromJson(Map<String, dynamic> json) => _$PluginRepoInfoFromJson(json);

@override final  String name;
@override final  String url;
@override final  String? maintainer;

/// Create a copy of PluginRepoInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PluginRepoInfoCopyWith<_PluginRepoInfo> get copyWith => __$PluginRepoInfoCopyWithImpl<_PluginRepoInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PluginRepoInfoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PluginRepoInfo&&(identical(other.name, name) || other.name == name)&&(identical(other.url, url) || other.url == url)&&(identical(other.maintainer, maintainer) || other.maintainer == maintainer));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,url,maintainer);

@override
String toString() {
  return 'PluginRepoInfo(name: $name, url: $url, maintainer: $maintainer)';
}


}

/// @nodoc
abstract mixin class _$PluginRepoInfoCopyWith<$Res> implements $PluginRepoInfoCopyWith<$Res> {
  factory _$PluginRepoInfoCopyWith(_PluginRepoInfo value, $Res Function(_PluginRepoInfo) _then) = __$PluginRepoInfoCopyWithImpl;
@override @useResult
$Res call({
 String name, String url, String? maintainer
});




}
/// @nodoc
class __$PluginRepoInfoCopyWithImpl<$Res>
    implements _$PluginRepoInfoCopyWith<$Res> {
  __$PluginRepoInfoCopyWithImpl(this._self, this._then);

  final _PluginRepoInfo _self;
  final $Res Function(_PluginRepoInfo) _then;

/// Create a copy of PluginRepoInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? url = null,Object? maintainer = freezed,}) {
  return _then(_PluginRepoInfo(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,maintainer: freezed == maintainer ? _self.maintainer : maintainer // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$PluginManifestEntry {

 String get id; String get name; String get version; String get language; bool get nsfw; String? get iconUrl; String get codeUrl; String get checksum; String get minAppVersion; String? get description;
/// Create a copy of PluginManifestEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginManifestEntryCopyWith<PluginManifestEntry> get copyWith => _$PluginManifestEntryCopyWithImpl<PluginManifestEntry>(this as PluginManifestEntry, _$identity);

  /// Serializes this PluginManifestEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginManifestEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.version, version) || other.version == version)&&(identical(other.language, language) || other.language == language)&&(identical(other.nsfw, nsfw) || other.nsfw == nsfw)&&(identical(other.iconUrl, iconUrl) || other.iconUrl == iconUrl)&&(identical(other.codeUrl, codeUrl) || other.codeUrl == codeUrl)&&(identical(other.checksum, checksum) || other.checksum == checksum)&&(identical(other.minAppVersion, minAppVersion) || other.minAppVersion == minAppVersion)&&(identical(other.description, description) || other.description == description));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,version,language,nsfw,iconUrl,codeUrl,checksum,minAppVersion,description);

@override
String toString() {
  return 'PluginManifestEntry(id: $id, name: $name, version: $version, language: $language, nsfw: $nsfw, iconUrl: $iconUrl, codeUrl: $codeUrl, checksum: $checksum, minAppVersion: $minAppVersion, description: $description)';
}


}

/// @nodoc
abstract mixin class $PluginManifestEntryCopyWith<$Res>  {
  factory $PluginManifestEntryCopyWith(PluginManifestEntry value, $Res Function(PluginManifestEntry) _then) = _$PluginManifestEntryCopyWithImpl;
@useResult
$Res call({
 String id, String name, String version, String language, bool nsfw, String? iconUrl, String codeUrl, String checksum, String minAppVersion, String? description
});




}
/// @nodoc
class _$PluginManifestEntryCopyWithImpl<$Res>
    implements $PluginManifestEntryCopyWith<$Res> {
  _$PluginManifestEntryCopyWithImpl(this._self, this._then);

  final PluginManifestEntry _self;
  final $Res Function(PluginManifestEntry) _then;

/// Create a copy of PluginManifestEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? version = null,Object? language = null,Object? nsfw = null,Object? iconUrl = freezed,Object? codeUrl = null,Object? checksum = null,Object? minAppVersion = null,Object? description = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,nsfw: null == nsfw ? _self.nsfw : nsfw // ignore: cast_nullable_to_non_nullable
as bool,iconUrl: freezed == iconUrl ? _self.iconUrl : iconUrl // ignore: cast_nullable_to_non_nullable
as String?,codeUrl: null == codeUrl ? _self.codeUrl : codeUrl // ignore: cast_nullable_to_non_nullable
as String,checksum: null == checksum ? _self.checksum : checksum // ignore: cast_nullable_to_non_nullable
as String,minAppVersion: null == minAppVersion ? _self.minAppVersion : minAppVersion // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PluginManifestEntry].
extension PluginManifestEntryPatterns on PluginManifestEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PluginManifestEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PluginManifestEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PluginManifestEntry value)  $default,){
final _that = this;
switch (_that) {
case _PluginManifestEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PluginManifestEntry value)?  $default,){
final _that = this;
switch (_that) {
case _PluginManifestEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String version,  String language,  bool nsfw,  String? iconUrl,  String codeUrl,  String checksum,  String minAppVersion,  String? description)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PluginManifestEntry() when $default != null:
return $default(_that.id,_that.name,_that.version,_that.language,_that.nsfw,_that.iconUrl,_that.codeUrl,_that.checksum,_that.minAppVersion,_that.description);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String version,  String language,  bool nsfw,  String? iconUrl,  String codeUrl,  String checksum,  String minAppVersion,  String? description)  $default,) {final _that = this;
switch (_that) {
case _PluginManifestEntry():
return $default(_that.id,_that.name,_that.version,_that.language,_that.nsfw,_that.iconUrl,_that.codeUrl,_that.checksum,_that.minAppVersion,_that.description);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String version,  String language,  bool nsfw,  String? iconUrl,  String codeUrl,  String checksum,  String minAppVersion,  String? description)?  $default,) {final _that = this;
switch (_that) {
case _PluginManifestEntry() when $default != null:
return $default(_that.id,_that.name,_that.version,_that.language,_that.nsfw,_that.iconUrl,_that.codeUrl,_that.checksum,_that.minAppVersion,_that.description);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PluginManifestEntry implements PluginManifestEntry {
  const _PluginManifestEntry({required this.id, required this.name, required this.version, required this.language, this.nsfw = false, this.iconUrl, required this.codeUrl, required this.checksum, required this.minAppVersion, this.description});
  factory _PluginManifestEntry.fromJson(Map<String, dynamic> json) => _$PluginManifestEntryFromJson(json);

@override final  String id;
@override final  String name;
@override final  String version;
@override final  String language;
@override@JsonKey() final  bool nsfw;
@override final  String? iconUrl;
@override final  String codeUrl;
@override final  String checksum;
@override final  String minAppVersion;
@override final  String? description;

/// Create a copy of PluginManifestEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PluginManifestEntryCopyWith<_PluginManifestEntry> get copyWith => __$PluginManifestEntryCopyWithImpl<_PluginManifestEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PluginManifestEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PluginManifestEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.version, version) || other.version == version)&&(identical(other.language, language) || other.language == language)&&(identical(other.nsfw, nsfw) || other.nsfw == nsfw)&&(identical(other.iconUrl, iconUrl) || other.iconUrl == iconUrl)&&(identical(other.codeUrl, codeUrl) || other.codeUrl == codeUrl)&&(identical(other.checksum, checksum) || other.checksum == checksum)&&(identical(other.minAppVersion, minAppVersion) || other.minAppVersion == minAppVersion)&&(identical(other.description, description) || other.description == description));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,version,language,nsfw,iconUrl,codeUrl,checksum,minAppVersion,description);

@override
String toString() {
  return 'PluginManifestEntry(id: $id, name: $name, version: $version, language: $language, nsfw: $nsfw, iconUrl: $iconUrl, codeUrl: $codeUrl, checksum: $checksum, minAppVersion: $minAppVersion, description: $description)';
}


}

/// @nodoc
abstract mixin class _$PluginManifestEntryCopyWith<$Res> implements $PluginManifestEntryCopyWith<$Res> {
  factory _$PluginManifestEntryCopyWith(_PluginManifestEntry value, $Res Function(_PluginManifestEntry) _then) = __$PluginManifestEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String version, String language, bool nsfw, String? iconUrl, String codeUrl, String checksum, String minAppVersion, String? description
});




}
/// @nodoc
class __$PluginManifestEntryCopyWithImpl<$Res>
    implements _$PluginManifestEntryCopyWith<$Res> {
  __$PluginManifestEntryCopyWithImpl(this._self, this._then);

  final _PluginManifestEntry _self;
  final $Res Function(_PluginManifestEntry) _then;

/// Create a copy of PluginManifestEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? version = null,Object? language = null,Object? nsfw = null,Object? iconUrl = freezed,Object? codeUrl = null,Object? checksum = null,Object? minAppVersion = null,Object? description = freezed,}) {
  return _then(_PluginManifestEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,nsfw: null == nsfw ? _self.nsfw : nsfw // ignore: cast_nullable_to_non_nullable
as bool,iconUrl: freezed == iconUrl ? _self.iconUrl : iconUrl // ignore: cast_nullable_to_non_nullable
as String?,codeUrl: null == codeUrl ? _self.codeUrl : codeUrl // ignore: cast_nullable_to_non_nullable
as String,checksum: null == checksum ? _self.checksum : checksum // ignore: cast_nullable_to_non_nullable
as String,minAppVersion: null == minAppVersion ? _self.minAppVersion : minAppVersion // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
