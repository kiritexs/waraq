// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 0.4 spike — verify Arabic RTL rendering on Windows.
//
// This is THE critical spike — it's the bug that motivated the project
// (LNReader had Arabic text-align issues). We test each known LNReader
// failure mode plus scroll perf with a long Arabic chapter.
//
// Run:
//   flutter run -d windows -t lib/spike/04_arabic_rtl.dart
//
// Visual verification required: launch the app, scroll through each
// section, and compare against the checklist at the bottom of the
// home screen. If anything looks broken, document it.
//
// This file lives under lib/spike/ and will be deleted before v1 ships.

import 'package:extended_text/extended_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phase 0.4 — Arabic RTL',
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
  bool _testsRun = false;
  final List<String> _log = [];

  void _print(String line) {
    // ignore: avoid_print
    print('[spike] $line');
    if (mounted) setState(() => _log.add(line));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_testsRun) return;
      _testsRun = true;
      _runTests();
    });
  }

  void _runTests() {
    _print('--- Phase 0.4 starting ---');
    _print('OK app booted, all rendering done in build()');
    _print('OK Directionality(rtl) compiles');
    _print('OK extended_text widget compiles');
    _print('OK super_sliver_list widget compiles');
    _print('');
    _print('=== Phase 0.4 PROGRAMMATIC RESULT: app loaded ===');
    _print('Visual verification required:');
    _print('  1. Scroll each test section above');
    _print('  2. Tap "Open 1000-paragraph Arabic chapter"');
    _print('  3. Verify scroll stays smooth (60 fps)');
    _print('  4. Tick off each item in the visual checklist');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phase 0.4 — Arabic RTL')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _Heading('1. Pure Arabic paragraph'),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'كان يا ما كان في قديم الزمان، في مدينة بعيدة، صبي اسمه أحمد. '
              'كان يحب القراءة كثيراً، وكان يقرأ كل يوم ساعتين على الأقل قبل النوم. '
              'في إحدى الليالي، عثر على كتاب قديم في مكتبة جده.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('2. Pure English (LTR baseline)'),
          Text(
            'Once upon a time, in a faraway city, there lived a boy named '
            'Ahmed who loved reading. Every day, before bed, he would read '
            'for at least two hours. One night, he found an old book.',
            style: TextStyle(fontSize: 18, height: 1.5),
          ),
          Divider(height: 32),

          _Heading('3. Mixed Arabic + English (BiDi test)'),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'ذهب أحمد إلى New York في عام 2024 لمقابلة الكاتب المشهور '
              'Mr. Smith. كانت الرحلة طويلة جداً واستغرقت 14 hours.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('4. Arabic with Hindi-Arabic numerals'),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'في عام ٢٠٢٤ سافر أحمد إلى مدينة بعيدة. كان معه ٥ كتب و٣ مجلات '
              'وقرأها جميعاً في ٧ أيام.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('5. Arabic with emojis'),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'أحب القراءة 📚 جداً! خاصة في المساء 🌙 مع كأس من الشاي ☕. '
              'الكتب الجيدة 📖 تجعلني سعيداً 😊.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('6. Selectable Arabic (copy test)'),
          Text(
            'Long-press or drag to select Arabic text below:',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.rtl,
            child: SelectableText(
              'هذا النص قابل للتحديد والنسخ. جرّب أن تحدد كلمة أو جملة '
              'كاملة وتنسخها إلى الحافظة.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('7. extended_text (richer BiDi)'),
          Directionality(
            textDirection: TextDirection.rtl,
            child: ExtendedText(
              'هذا اختبار لمكتبة extended_text التي توفر معالجة أفضل '
              'للنصوص المختلطة Arabic + English. سنستخدمها في القارئ.',
              style: TextStyle(fontSize: 18, height: 1.8, letterSpacing: 0),
            ),
          ),
          Divider(height: 32),

          _Heading('8. Long-chapter scroll-perf test'),
          _OpenLongChapterButton(),
          Divider(height: 32),

          _Heading('Visual checklist (verify each)'),
          Text(
            '☐ Pure Arabic reads right-to-left correctly\n'
            '☐ Punctuation (.) appears on the LEFT side of Arabic lines\n'
            '☐ English/Latin words inside Arabic stay LTR (e.g. New York)\n'
            '☐ Western numerals (2024, 14) stay LTR inside Arabic\n'
            '☐ Hindi-Arabic numerals (٢٠٢٤) render in correct script\n'
            '☐ No broken ligatures (letters connect smoothly)\n'
            '☐ No glyph gaps or boxes/squares appearing\n'
            '☐ Emojis render as emojis (not boxes)\n'
            '☐ Long-press selection works on Arabic text\n'
            '☐ Copied Arabic pastes back in correct order\n'
            '☐ extended_text renders identically (or better) to plain Text\n'
            '☐ Long chapter scrolls at 60 fps with no jank',
            style: TextStyle(fontSize: 14, height: 1.7),
          ),
          SizedBox(height: 32),
          Text(
            '--- log ---',
            style: TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          SizedBox(height: 8),
          _LogView(),
        ],
      ),
    );
  }
}

class _LogView extends StatelessWidget {
  const _LogView();

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_SpikeHomeState>();
    return SelectableText(
      state?._log.join('\n') ?? '',
      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    );
  }
}

class _OpenLongChapterButton extends StatelessWidget {
  const _OpenLongChapterButton();

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      icon: const Icon(Icons.menu_book),
      label: const Text('Open 1000-paragraph Arabic chapter'),
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const _LongChapterScreen()),
        );
      },
    );
  }
}

class _LongChapterScreen extends StatelessWidget {
  const _LongChapterScreen();

  static final _paragraphs = List.generate(
    1000,
    (i) =>
        'فقرة رقم ${i + 1}: كان أحمد يقرأ كتاباً ممتعاً جداً، وكان يستمتع '
        'بكل كلمة فيه. اشتراه من المكتبة في الأسبوع الماضي وقرأه في يومين.',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Long Chapter Scroll Test')),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SuperSliverList.builder(
                itemCount: _paragraphs.length,
                itemBuilder: (ctx, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _paragraphs[i],
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.8,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
