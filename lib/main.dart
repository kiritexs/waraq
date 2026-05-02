// Entry point. Wraps the app in a Riverpod ProviderScope so providers
// declared anywhere in the tree are accessible. Everything else lives in
// app.dart.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  runApp(const ProviderScope(child: NovelApp()));
}
