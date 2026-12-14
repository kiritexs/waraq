// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A stand-in for the native file dialogs.
//
// Since file_picker 12 the app calls static entry points
// (`FilePicker.pickFile()`, `.saveFile()`, `.pickDirectory()`), which all go
// through the swappable `FilePickerPlatform.instance`. A test installs this
// with [installFakeFilePicker], tells it what the "dialog" answers, and the
// real instance comes back after the test.
//
// `extends`, not `implements`: `FilePickerPlatform` is a `PlatformInterface`
// and rejects an instance without its private token. Extending also keeps any
// method a newer file_picker adds at its default body, so a dependency bump
// breaks this file only when the app starts calling something new.

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

/// Installs a fresh [FakeFilePicker] for the current test and restores the
/// previous instance when it ends.
FakeFilePicker installFakeFilePicker() {
  final original = FilePickerPlatform.instance;
  final fake = FakeFilePicker();
  FilePickerPlatform.instance = fake;
  addTearDown(() => FilePickerPlatform.instance = original);
  return fake;
}

class FakeFilePicker extends FilePickerPlatform {
  /// What the folder dialog answers; null models the user cancelling.
  ///
  /// The fake answers [getDirectoryPath], the method every desktop
  /// implementation overrides, so the app's `pickDirectory()` call goes
  /// through the base class's real path → `Uri.directory` conversion, as it
  /// does on a real desktop.
  String? directory;

  /// What the open dialog answers; null models the user cancelling.
  PlatformFile? file;

  /// What the save dialog does with the bytes: the real platforms write them
  /// and answer the saved file's URI. Unset, it answers null — the user
  /// cancelled.
  Future<Uri?> Function(String fileName, Uint8List bytes)? onSave;

  /// Every dialog opened, in order, by method name.
  final List<String> opened = [];

  /// The title the app gave the last dialog.
  String? lastDialogTitle;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    opened.add('getDirectoryPath');
    lastDialogTitle = dialogTitle;
    return directory;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    opened.add('pickFile');
    lastDialogTitle = dialogTitle;
    return file;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    opened.add('saveFile');
    lastDialogTitle = dialogTitle;
    return onSave?.call(fileName, bytes);
  }
}

/// A picked file held in memory, or one that can't be read.
final class FakePlatformFile extends PlatformFile {
  FakePlatformFile(this.name, List<int> bytes)
    : _bytes = Uint8List.fromList(bytes),
      _error = null;

  /// A file the platform listed but cannot read — gone, locked, or a
  /// revoked content:// grant. Reading it throws [error].
  FakePlatformFile.unreadable(this.name, Object error)
    : _bytes = null,
      _error = error;

  final Uint8List? _bytes;
  final Object? _error;

  @override
  final String name;

  @override
  Uri get uri => Uri(scheme: 'file', path: '/picked/$name');

  // The app never asks for an XFile; the type is inherited, so this file
  // does not need cross_file as a dependency.
  @override
  get xFile => throw UnsupportedError('not used by the app');

  @override
  int? lengthSync() => _bytes?.length;

  @override
  Future<int?> length() async => _bytes?.length;

  @override
  Future<Uint8List> readAsBytes() async {
    final error = _error;
    if (error != null) throw error;
    return _bytes!;
  }

  @override
  Stream<Uint8List> readAsByteStream() async* {
    yield await readAsBytes();
  }
}
