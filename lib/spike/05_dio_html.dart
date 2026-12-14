// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 0.5 spike — verify the full novel-scraping pipeline:
//   Dio fetch  →  html parse  →  extract structured data  →  render in RTL
//
// We fetch a real Arabic Wikipedia article, extract the title and first
// paragraph, and render them. This proves the same pipeline a community
// plugin would use (Dio for HTTP, host-side html for parsing).
//
// Run:
//   flutter run -d windows -t lib/spike/05_dio_html.dart
//
// This file lives under lib/spike/ and will be deleted before v1 ships.

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:html/parser.dart' show parse;

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phase 0.5 — Dio + HTML',
      home: const SpikeHome(),
      theme: ThemeData(useMaterial3: true),
    );
  }
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});

  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  final List<String> _log = [];
  bool _running = false;
  String? _arabicTitle;
  String? _arabicParagraph;
  String? _englishTitle;
  String? _englishParagraph;

  void _print(String line) {
    // ignore: avoid_print
    print('[spike] $line');
    if (mounted) setState(() => _log.add(line));
  }

  Future<void> _runTests() async {
    if (_running) return;
    setState(() {
      _running = true;
      _log.clear();
      _arabicTitle = null;
      _arabicParagraph = null;
      _englishTitle = null;
      _englishParagraph = null;
    });
    _print('--- Phase 0.5 starting ---');

    var passed = 0;
    var failed = 0;

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'User-Agent':
              'Novel-Reader-Spike/0.0.1 (https://github.com/kiritexs/waraq)',
        },
      ),
    );

    // ─── Test A: Arabic Wikipedia ──────────────────────────────────
    try {
      const url =
          'https://ar.wikipedia.org/wiki/%D8%B1%D9%88%D8%A7%D9%8A%D8%A9';
      _print('A1. Fetching Arabic article (روا��ة)…');
      final response = await dio.get<String>(url);

      if (response.statusCode == 200 && (response.data?.length ?? 0) > 1000) {
        _print(
          'A1 OK Dio: ${response.statusCode}, ${response.data!.length} bytes',
        );
        passed++;
      } else {
        _print(
          'A1 FAIL: ${response.statusCode}, ${response.data?.length ?? 0} bytes',
        );
        failed++;
      }

      _print('A2. Parsing HTML…');
      final doc = parse(response.data!);
      _print('A2 OK parsed');
      passed++;

      _print('A3. Extracting <h1> title…');
      final titleEl =
          doc.querySelector('h1#firstHeading') ?? doc.querySelector('h1');
      if (titleEl != null && titleEl.text.trim().isNotEmpty) {
        final title = titleEl.text.trim();
        _print('A3 OK title: "$title"');
        if (mounted) setState(() => _arabicTitle = title);
        passed++;
      } else {
        _print('A3 FAIL no h1 found');
        failed++;
      }

      _print('A4. Extracting first substantive paragraph…');
      final paragraphs = doc.querySelectorAll('.mw-parser-output > p');
      final first = paragraphs.cast<dynamic>().firstWhere(
        (p) => (p as dynamic).text.trim().length > 80,
        orElse: () => paragraphs.isNotEmpty ? paragraphs.first : null,
      );
      if (first != null) {
        final text = (first as dynamic).text.trim() as String;
        final preview = text.length > 120 ? '${text.substring(0, 120)}…' : text;
        _print('A4 OK paragraph (${text.length} chars): $preview');
        if (mounted) setState(() => _arabicParagraph = text);
        passed++;
      } else {
        _print('A4 FAIL no substantive <p> in .mw-parser-output');
        failed++;
      }
    } catch (e, st) {
      _print('A FATAL $e');
      _print(st.toString().split('\n').take(3).join('\n'));
      failed++;
    }

    // ─── Test B: English Wikipedia ─────────────────────────────────
    try {
      const url = 'https://en.wikipedia.org/wiki/Novel';
      _print('B1. Fetching English article (Novel)…');
      final response = await dio.get<String>(url);

      if (response.statusCode == 200 && (response.data?.length ?? 0) > 1000) {
        _print(
          'B1 OK Dio: ${response.statusCode}, ${response.data!.length} bytes',
        );
        passed++;
      } else {
        _print('B1 FAIL: ${response.statusCode}');
        failed++;
      }

      final doc = parse(response.data!);
      final titleEl =
          doc.querySelector('h1#firstHeading') ?? doc.querySelector('h1');
      if (titleEl != null) {
        final title = titleEl.text.trim();
        _print('B2 OK title: "$title"');
        if (mounted) setState(() => _englishTitle = title);
        passed++;
      } else {
        failed++;
      }

      final paragraphs = doc.querySelectorAll('.mw-parser-output > p');
      final first = paragraphs.cast<dynamic>().firstWhere(
        (p) => (p as dynamic).text.trim().length > 80,
        orElse: () => paragraphs.isNotEmpty ? paragraphs.first : null,
      );
      if (first != null) {
        final text = (first as dynamic).text.trim() as String;
        _print('B3 OK paragraph (${text.length} chars)');
        if (mounted) setState(() => _englishParagraph = text);
        passed++;
      } else {
        failed++;
      }
    } catch (e, st) {
      _print('B FATAL $e');
      _print(st.toString().split('\n').take(3).join('\n'));
      failed++;
    }

    // ─── Test C: 404 handling ──────────────────────────────────────
    try {
      _print('C1. Testing 404 handling…');
      final ts = DateTime.now().millisecondsSinceEpoch;
      await dio.get<String>(
        'https://en.wikipedia.org/wiki/__not_a_real_page_$ts',
      );
      _print('C1 FAIL 404 did not throw');
      failed++;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        _print('C1 OK DioException with status 404');
        passed++;
      } else {
        _print('C1 FAIL: got ${e.response?.statusCode}');
        failed++;
      }
    }

    // ─── Test D: invalid hostname ──────────────────────────────────
    try {
      _print('D1. Testing invalid hostname…');
      await dio.get<String>(
        'https://this-domain-definitely-does-not-exist-xyz-12345.invalid/',
      );
      _print('D1 FAIL bad hostname did not throw');
      failed++;
    } on DioException catch (e) {
      _print('D1 OK DioException: ${e.type}');
      passed++;
    }

    _print('');
    _print('=== Phase 0.5 RESULT: $passed passed, $failed failed ===');
    if (mounted) setState(() => _running = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTests());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phase 0.5 — Dio + HTML'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Re-run',
            onPressed: _running ? null : _runTests,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_arabicTitle != null) ...[
                const Text(
                  'Arabic article (RTL render):',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _arabicTitle!,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_arabicParagraph != null)
                        Text(
                          _arabicParagraph!,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.8,
                            letterSpacing: 0,
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 32),
              ],
              if (_englishTitle != null) ...[
                const Text(
                  'English article (LTR render):',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  _englishTitle!,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (_englishParagraph != null)
                  Text(
                    _englishParagraph!,
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                const Divider(height: 32),
              ],
              const Text(
                '--- log ---',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
              const SizedBox(height: 8),
              SelectableText(
                _log.join('\n'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
