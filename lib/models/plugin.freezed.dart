// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'plugin.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Plugin {

 String get id; String get name; String get language; String get version; String get repoUrl; String get jsCode; String? get iconPath; bool get isNsfw; DateTime? get installedAt; bool get enabled;
/// Create a copy of Plugin
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginCopyWith<Plugin> get copyWith => _$PluginCopyWithImpl<Plugin>(this as Plugin, _$identity);

  /// Serializes this Plugin to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Plugin&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.language, language) || other.language == language)&&(identical(other.version, version) || other.version == version)&&(identical(other.repoUrl, repoUrl) || other.repoUrl == repoUrl)&&(identical(other.jsCode, jsCode) || other.jsCode == jsCode)&&(identical(other.iconPath, iconPath) || other.iconPath == iconPath)&&(identical(other.isNsfw, isNsfw) || other.isNsfw == isNsfw)&&(identical(other.installedAt, installedAt) || other.installedAt == installedAt)&&(identical(other.enabled, enabled) || other.enabled == enabled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,language,version,repoUrl,jsCode,iconPath,isNsfw,installedAt,enabled);

@override
String toString() {
  return 'Plugin(id: $id, name: $name, language: $language, version: $version, repoUrl: $repoUrl, jsCode: $jsCode, iconPath: $iconPath, isNsfw: $isNsfw, installedAt: $installedAt, enabled: $enabled)';
}


}

/// @nodoc
abstract mixin class $PluginCopyWith<$Res>  {
  factory $PluginCopyWith(Plugin value, $Res Function(Plugin) _then) = _$PluginCopyWithImpl;
@useResult
$Res call({
 String id, String name, String language, String version, String repoUrl, String jsCode, String? iconPath, bool isNsfw, DateTime? installedAt, bool enabled
});




}
/// @nodoc
class _$PluginCopyWithImpl<$Res>
    implements $PluginCopyWith<$Res> {
  _$PluginCopyWithImpl(this._self, this._then);

  final Plugin _self;
  final $Res Function(Plugin) _then;

/// Create a copy of Plugin
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? language = null,Object? version = null,Object? repoUrl = null,Object? jsCode = null,Object? iconPath = freezed,Object? isNsfw = null,Object? installedAt = freezed,Object? enabled = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,repoUrl: null == repoUrl ? _self.repoUrl : repoUrl // ignore: cast_nullable_to_non_nullable
as String,jsCode: null == jsCode ? _self.jsCode : jsCode // ignore: cast_nullable_to_non_nullable
as String,iconPath: freezed == iconPath ? _self.iconPath : iconPath // ignore: cast_nullable_to_non_nullable
as String?,isNsfw: null == isNsfw ? _self.isNsfw : isNsfw // ignore: cast_nullable_to_non_nullable
as bool,installedAt: freezed == installedAt ? _self.installedAt : installedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Plugin].
extension PluginPatterns on Plugin {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Plugin value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Plugin() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Plugin value)  $default,){
final _that = this;
switch (_that) {
case _Plugin():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Plugin value)?  $default,){
final _that = this;
switch (_that) {
case _Plugin() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String language,  String version,  String repoUrl,  String jsCode,  String? iconPath,  bool isNsfw,  DateTime? installedAt,  bool enabled)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Plugin() when $default != null:
return $default(_that.id,_that.name,_that.language,_that.version,_that.repoUrl,_that.jsCode,_that.iconPath,_that.isNsfw,_that.installedAt,_that.enabled);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String language,  String version,  String repoUrl,  String jsCode,  String? iconPath,  bool isNsfw,  DateTime? installedAt,  bool enabled)  $default,) {final _that = this;
switch (_that) {
case _Plugin():
return $default(_that.id,_that.name,_that.language,_that.version,_that.repoUrl,_that.jsCode,_that.iconPath,_that.isNsfw,_that.installedAt,_that.enabled);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String language,  String version,  String repoUrl,  String jsCode,  String? iconPath,  bool isNsfw,  DateTime? installedAt,  bool enabled)?  $default,) {final _that = this;
switch (_that) {
case _Plugin() when $default != null:
return $default(_that.id,_that.name,_that.language,_that.version,_that.repoUrl,_that.jsCode,_that.iconPath,_that.isNsfw,_that.installedAt,_that.enabled);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Plugin implements Plugin {
  const _Plugin({required this.id, required this.name, required this.language, required this.version, required this.repoUrl, required this.jsCode, this.iconPath, this.isNsfw = false, this.installedAt, this.enabled = true});
  factory _Plugin.fromJson(Map<String, dynamic> json) => _$PluginFromJson(json);

@override final  String id;
@override final  String name;
@override final  String language;
@override final  String version;
@override final  String repoUrl;
@override final  String jsCode;
@override final  String? iconPath;
@override@JsonKey() final  bool isNsfw;
@override final  DateTime? installedAt;
@override@JsonKey() final  bool enabled;

/// Create a copy of Plugin
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PluginCopyWith<_Plugin> get copyWith => __$PluginCopyWithImpl<_Plugin>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PluginToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Plugin&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.language, language) || other.language == language)&&(identical(other.version, version) || other.version == version)&&(identical(other.repoUrl, repoUrl) || other.repoUrl == repoUrl)&&(identical(other.jsCode, jsCode) || other.jsCode == jsCode)&&(identical(other.iconPath, iconPath) || other.iconPath == iconPath)&&(identical(other.isNsfw, isNsfw) || other.isNsfw == isNsfw)&&(identical(other.installedAt, installedAt) || other.installedAt == installedAt)&&(identical(other.enabled, enabled) || other.enabled == enabled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,language,version,repoUrl,jsCode,iconPath,isNsfw,installedAt,enabled);

@override
String toString() {
  return 'Plugin(id: $id, name: $name, language: $language, version: $version, repoUrl: $repoUrl, jsCode: $jsCode, iconPath: $iconPath, isNsfw: $isNsfw, installedAt: $installedAt, enabled: $enabled)';
}


}

/// @nodoc
abstract mixin class _$PluginCopyWith<$Res> implements $PluginCopyWith<$Res> {
  factory _$PluginCopyWith(_Plugin value, $Res Function(_Plugin) _then) = __$PluginCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String language, String version, String repoUrl, String jsCode, String? iconPath, bool isNsfw, DateTime? installedAt, bool enabled
});




}
/// @nodoc
class __$PluginCopyWithImpl<$Res>
    implements _$PluginCopyWith<$Res> {
  __$PluginCopyWithImpl(this._self, this._then);

  final _Plugin _self;
  final $Res Function(_Plugin) _then;

/// Create a copy of Plugin
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? language = null,Object? version = null,Object? repoUrl = null,Object? jsCode = null,Object? iconPath = freezed,Object? isNsfw = null,Object? installedAt = freezed,Object? enabled = null,}) {
  return _then(_Plugin(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,repoUrl: null == repoUrl ? _self.repoUrl : repoUrl // ignore: cast_nullable_to_non_nullable
as String,jsCode: null == jsCode ? _self.jsCode : jsCode // ignore: cast_nullable_to_non_nullable
as String,iconPath: freezed == iconPath ? _self.iconPath : iconPath // ignore: cast_nullable_to_non_nullable
as String?,isNsfw: null == isNsfw ? _self.isNsfw : isNsfw // ignore: cast_nullable_to_non_nullable
as bool,installedAt: freezed == installedAt ? _self.installedAt : installedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
