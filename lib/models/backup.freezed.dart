// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'backup.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Backup {

 int get schemaVersion; DateTime get createdAt; String get appVersion; List<Novel> get novels; List<Chapter> get chapters; List<BackupPluginRef> get plugins; List<BackupCategory> get categories; Map<String, String> get settings;
/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupCopyWith<Backup> get copyWith => _$BackupCopyWithImpl<Backup>(this as Backup, _$identity);

  /// Serializes this Backup to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Backup&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.appVersion, appVersion) || other.appVersion == appVersion)&&const DeepCollectionEquality().equals(other.novels, novels)&&const DeepCollectionEquality().equals(other.chapters, chapters)&&const DeepCollectionEquality().equals(other.plugins, plugins)&&const DeepCollectionEquality().equals(other.categories, categories)&&const DeepCollectionEquality().equals(other.settings, settings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,schemaVersion,createdAt,appVersion,const DeepCollectionEquality().hash(novels),const DeepCollectionEquality().hash(chapters),const DeepCollectionEquality().hash(plugins),const DeepCollectionEquality().hash(categories),const DeepCollectionEquality().hash(settings));

@override
String toString() {
  return 'Backup(schemaVersion: $schemaVersion, createdAt: $createdAt, appVersion: $appVersion, novels: $novels, chapters: $chapters, plugins: $plugins, categories: $categories, settings: $settings)';
}


}

/// @nodoc
abstract mixin class $BackupCopyWith<$Res>  {
  factory $BackupCopyWith(Backup value, $Res Function(Backup) _then) = _$BackupCopyWithImpl;
@useResult
$Res call({
 int schemaVersion, DateTime createdAt, String appVersion, List<Novel> novels, List<Chapter> chapters, List<BackupPluginRef> plugins, List<BackupCategory> categories, Map<String, String> settings
});




}
/// @nodoc
class _$BackupCopyWithImpl<$Res>
    implements $BackupCopyWith<$Res> {
  _$BackupCopyWithImpl(this._self, this._then);

  final Backup _self;
  final $Res Function(Backup) _then;

/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? schemaVersion = null,Object? createdAt = null,Object? appVersion = null,Object? novels = null,Object? chapters = null,Object? plugins = null,Object? categories = null,Object? settings = null,}) {
  return _then(_self.copyWith(
schemaVersion: null == schemaVersion ? _self.schemaVersion : schemaVersion // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,appVersion: null == appVersion ? _self.appVersion : appVersion // ignore: cast_nullable_to_non_nullable
as String,novels: null == novels ? _self.novels : novels // ignore: cast_nullable_to_non_nullable
as List<Novel>,chapters: null == chapters ? _self.chapters : chapters // ignore: cast_nullable_to_non_nullable
as List<Chapter>,plugins: null == plugins ? _self.plugins : plugins // ignore: cast_nullable_to_non_nullable
as List<BackupPluginRef>,categories: null == categories ? _self.categories : categories // ignore: cast_nullable_to_non_nullable
as List<BackupCategory>,settings: null == settings ? _self.settings : settings // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [Backup].
extension BackupPatterns on Backup {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Backup value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Backup() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Backup value)  $default,){
final _that = this;
switch (_that) {
case _Backup():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Backup value)?  $default,){
final _that = this;
switch (_that) {
case _Backup() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int schemaVersion,  DateTime createdAt,  String appVersion,  List<Novel> novels,  List<Chapter> chapters,  List<BackupPluginRef> plugins,  List<BackupCategory> categories,  Map<String, String> settings)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Backup() when $default != null:
return $default(_that.schemaVersion,_that.createdAt,_that.appVersion,_that.novels,_that.chapters,_that.plugins,_that.categories,_that.settings);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int schemaVersion,  DateTime createdAt,  String appVersion,  List<Novel> novels,  List<Chapter> chapters,  List<BackupPluginRef> plugins,  List<BackupCategory> categories,  Map<String, String> settings)  $default,) {final _that = this;
switch (_that) {
case _Backup():
return $default(_that.schemaVersion,_that.createdAt,_that.appVersion,_that.novels,_that.chapters,_that.plugins,_that.categories,_that.settings);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int schemaVersion,  DateTime createdAt,  String appVersion,  List<Novel> novels,  List<Chapter> chapters,  List<BackupPluginRef> plugins,  List<BackupCategory> categories,  Map<String, String> settings)?  $default,) {final _that = this;
switch (_that) {
case _Backup() when $default != null:
return $default(_that.schemaVersion,_that.createdAt,_that.appVersion,_that.novels,_that.chapters,_that.plugins,_that.categories,_that.settings);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Backup implements Backup {
  const _Backup({this.schemaVersion = 1, required this.createdAt, required this.appVersion, final  List<Novel> novels = const <Novel>[], final  List<Chapter> chapters = const <Chapter>[], final  List<BackupPluginRef> plugins = const <BackupPluginRef>[], final  List<BackupCategory> categories = const <BackupCategory>[], final  Map<String, String> settings = const <String, String>{}}): _novels = novels,_chapters = chapters,_plugins = plugins,_categories = categories,_settings = settings;
  factory _Backup.fromJson(Map<String, dynamic> json) => _$BackupFromJson(json);

@override@JsonKey() final  int schemaVersion;
@override final  DateTime createdAt;
@override final  String appVersion;
 final  List<Novel> _novels;
@override@JsonKey() List<Novel> get novels {
  if (_novels is EqualUnmodifiableListView) return _novels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_novels);
}

 final  List<Chapter> _chapters;
@override@JsonKey() List<Chapter> get chapters {
  if (_chapters is EqualUnmodifiableListView) return _chapters;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_chapters);
}

 final  List<BackupPluginRef> _plugins;
@override@JsonKey() List<BackupPluginRef> get plugins {
  if (_plugins is EqualUnmodifiableListView) return _plugins;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_plugins);
}

 final  List<BackupCategory> _categories;
@override@JsonKey() List<BackupCategory> get categories {
  if (_categories is EqualUnmodifiableListView) return _categories;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_categories);
}

 final  Map<String, String> _settings;
@override@JsonKey() Map<String, String> get settings {
  if (_settings is EqualUnmodifiableMapView) return _settings;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_settings);
}


/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupCopyWith<_Backup> get copyWith => __$BackupCopyWithImpl<_Backup>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Backup&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.appVersion, appVersion) || other.appVersion == appVersion)&&const DeepCollectionEquality().equals(other._novels, _novels)&&const DeepCollectionEquality().equals(other._chapters, _chapters)&&const DeepCollectionEquality().equals(other._plugins, _plugins)&&const DeepCollectionEquality().equals(other._categories, _categories)&&const DeepCollectionEquality().equals(other._settings, _settings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,schemaVersion,createdAt,appVersion,const DeepCollectionEquality().hash(_novels),const DeepCollectionEquality().hash(_chapters),const DeepCollectionEquality().hash(_plugins),const DeepCollectionEquality().hash(_categories),const DeepCollectionEquality().hash(_settings));

@override
String toString() {
  return 'Backup(schemaVersion: $schemaVersion, createdAt: $createdAt, appVersion: $appVersion, novels: $novels, chapters: $chapters, plugins: $plugins, categories: $categories, settings: $settings)';
}


}

/// @nodoc
abstract mixin class _$BackupCopyWith<$Res> implements $BackupCopyWith<$Res> {
  factory _$BackupCopyWith(_Backup value, $Res Function(_Backup) _then) = __$BackupCopyWithImpl;
@override @useResult
$Res call({
 int schemaVersion, DateTime createdAt, String appVersion, List<Novel> novels, List<Chapter> chapters, List<BackupPluginRef> plugins, List<BackupCategory> categories, Map<String, String> settings
});




}
/// @nodoc
class __$BackupCopyWithImpl<$Res>
    implements _$BackupCopyWith<$Res> {
  __$BackupCopyWithImpl(this._self, this._then);

  final _Backup _self;
  final $Res Function(_Backup) _then;

/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? schemaVersion = null,Object? createdAt = null,Object? appVersion = null,Object? novels = null,Object? chapters = null,Object? plugins = null,Object? categories = null,Object? settings = null,}) {
  return _then(_Backup(
schemaVersion: null == schemaVersion ? _self.schemaVersion : schemaVersion // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,appVersion: null == appVersion ? _self.appVersion : appVersion // ignore: cast_nullable_to_non_nullable
as String,novels: null == novels ? _self._novels : novels // ignore: cast_nullable_to_non_nullable
as List<Novel>,chapters: null == chapters ? _self._chapters : chapters // ignore: cast_nullable_to_non_nullable
as List<Chapter>,plugins: null == plugins ? _self._plugins : plugins // ignore: cast_nullable_to_non_nullable
as List<BackupPluginRef>,categories: null == categories ? _self._categories : categories // ignore: cast_nullable_to_non_nullable
as List<BackupCategory>,settings: null == settings ? _self._settings : settings // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}


/// @nodoc
mixin _$BackupPluginRef {

 String get id; String get repoUrl; String get version;
/// Create a copy of BackupPluginRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupPluginRefCopyWith<BackupPluginRef> get copyWith => _$BackupPluginRefCopyWithImpl<BackupPluginRef>(this as BackupPluginRef, _$identity);

  /// Serializes this BackupPluginRef to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupPluginRef&&(identical(other.id, id) || other.id == id)&&(identical(other.repoUrl, repoUrl) || other.repoUrl == repoUrl)&&(identical(other.version, version) || other.version == version));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,repoUrl,version);

@override
String toString() {
  return 'BackupPluginRef(id: $id, repoUrl: $repoUrl, version: $version)';
}


}

/// @nodoc
abstract mixin class $BackupPluginRefCopyWith<$Res>  {
  factory $BackupPluginRefCopyWith(BackupPluginRef value, $Res Function(BackupPluginRef) _then) = _$BackupPluginRefCopyWithImpl;
@useResult
$Res call({
 String id, String repoUrl, String version
});




}
/// @nodoc
class _$BackupPluginRefCopyWithImpl<$Res>
    implements $BackupPluginRefCopyWith<$Res> {
  _$BackupPluginRefCopyWithImpl(this._self, this._then);

  final BackupPluginRef _self;
  final $Res Function(BackupPluginRef) _then;

/// Create a copy of BackupPluginRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? repoUrl = null,Object? version = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,repoUrl: null == repoUrl ? _self.repoUrl : repoUrl // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupPluginRef].
extension BackupPluginRefPatterns on BackupPluginRef {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupPluginRef value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupPluginRef() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupPluginRef value)  $default,){
final _that = this;
switch (_that) {
case _BackupPluginRef():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupPluginRef value)?  $default,){
final _that = this;
switch (_that) {
case _BackupPluginRef() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String repoUrl,  String version)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupPluginRef() when $default != null:
return $default(_that.id,_that.repoUrl,_that.version);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String repoUrl,  String version)  $default,) {final _that = this;
switch (_that) {
case _BackupPluginRef():
return $default(_that.id,_that.repoUrl,_that.version);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String repoUrl,  String version)?  $default,) {final _that = this;
switch (_that) {
case _BackupPluginRef() when $default != null:
return $default(_that.id,_that.repoUrl,_that.version);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupPluginRef implements BackupPluginRef {
  const _BackupPluginRef({required this.id, required this.repoUrl, required this.version});
  factory _BackupPluginRef.fromJson(Map<String, dynamic> json) => _$BackupPluginRefFromJson(json);

@override final  String id;
@override final  String repoUrl;
@override final  String version;

/// Create a copy of BackupPluginRef
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupPluginRefCopyWith<_BackupPluginRef> get copyWith => __$BackupPluginRefCopyWithImpl<_BackupPluginRef>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupPluginRefToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupPluginRef&&(identical(other.id, id) || other.id == id)&&(identical(other.repoUrl, repoUrl) || other.repoUrl == repoUrl)&&(identical(other.version, version) || other.version == version));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,repoUrl,version);

@override
String toString() {
  return 'BackupPluginRef(id: $id, repoUrl: $repoUrl, version: $version)';
}


}

/// @nodoc
abstract mixin class _$BackupPluginRefCopyWith<$Res> implements $BackupPluginRefCopyWith<$Res> {
  factory _$BackupPluginRefCopyWith(_BackupPluginRef value, $Res Function(_BackupPluginRef) _then) = __$BackupPluginRefCopyWithImpl;
@override @useResult
$Res call({
 String id, String repoUrl, String version
});




}
/// @nodoc
class __$BackupPluginRefCopyWithImpl<$Res>
    implements _$BackupPluginRefCopyWith<$Res> {
  __$BackupPluginRefCopyWithImpl(this._self, this._then);

  final _BackupPluginRef _self;
  final $Res Function(_BackupPluginRef) _then;

/// Create a copy of BackupPluginRef
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? repoUrl = null,Object? version = null,}) {
  return _then(_BackupPluginRef(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,repoUrl: null == repoUrl ? _self.repoUrl : repoUrl // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$BackupCategory {

 String get name; int get sortOrder;
/// Create a copy of BackupCategory
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupCategoryCopyWith<BackupCategory> get copyWith => _$BackupCategoryCopyWithImpl<BackupCategory>(this as BackupCategory, _$identity);

  /// Serializes this BackupCategory to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BackupCategory&&(identical(other.name, name) || other.name == name)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,sortOrder);

@override
String toString() {
  return 'BackupCategory(name: $name, sortOrder: $sortOrder)';
}


}

/// @nodoc
abstract mixin class $BackupCategoryCopyWith<$Res>  {
  factory $BackupCategoryCopyWith(BackupCategory value, $Res Function(BackupCategory) _then) = _$BackupCategoryCopyWithImpl;
@useResult
$Res call({
 String name, int sortOrder
});




}
/// @nodoc
class _$BackupCategoryCopyWithImpl<$Res>
    implements $BackupCategoryCopyWith<$Res> {
  _$BackupCategoryCopyWithImpl(this._self, this._then);

  final BackupCategory _self;
  final $Res Function(BackupCategory) _then;

/// Create a copy of BackupCategory
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? sortOrder = null,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [BackupCategory].
extension BackupCategoryPatterns on BackupCategory {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BackupCategory value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BackupCategory() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BackupCategory value)  $default,){
final _that = this;
switch (_that) {
case _BackupCategory():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BackupCategory value)?  $default,){
final _that = this;
switch (_that) {
case _BackupCategory() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  int sortOrder)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BackupCategory() when $default != null:
return $default(_that.name,_that.sortOrder);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  int sortOrder)  $default,) {final _that = this;
switch (_that) {
case _BackupCategory():
return $default(_that.name,_that.sortOrder);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  int sortOrder)?  $default,) {final _that = this;
switch (_that) {
case _BackupCategory() when $default != null:
return $default(_that.name,_that.sortOrder);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BackupCategory implements BackupCategory {
  const _BackupCategory({required this.name, required this.sortOrder});
  factory _BackupCategory.fromJson(Map<String, dynamic> json) => _$BackupCategoryFromJson(json);

@override final  String name;
@override final  int sortOrder;

/// Create a copy of BackupCategory
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupCategoryCopyWith<_BackupCategory> get copyWith => __$BackupCategoryCopyWithImpl<_BackupCategory>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BackupCategoryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BackupCategory&&(identical(other.name, name) || other.name == name)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,sortOrder);

@override
String toString() {
  return 'BackupCategory(name: $name, sortOrder: $sortOrder)';
}


}

/// @nodoc
abstract mixin class _$BackupCategoryCopyWith<$Res> implements $BackupCategoryCopyWith<$Res> {
  factory _$BackupCategoryCopyWith(_BackupCategory value, $Res Function(_BackupCategory) _then) = __$BackupCategoryCopyWithImpl;
@override @useResult
$Res call({
 String name, int sortOrder
});




}
/// @nodoc
class __$BackupCategoryCopyWithImpl<$Res>
    implements _$BackupCategoryCopyWith<$Res> {
  __$BackupCategoryCopyWithImpl(this._self, this._then);

  final _BackupCategory _self;
  final $Res Function(_BackupCategory) _then;

/// Create a copy of BackupCategory
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? sortOrder = null,}) {
  return _then(_BackupCategory(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
