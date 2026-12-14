// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// BCP-47 tag → the label a reader recognises.
//
// Lifted out of `_LanguageHeader` so the extension list's headers and
// the language filter that hides those headers read the same table. Two
// copies would drift, and the way that shows up is a filter whose
// options do not match the sections they filter.

/// Falls back to the upper-cased tag itself, which is honest — a tag we
/// have no name for is still better shown than swallowed.
String languageLabel(String tag) {
  return switch (tag.toLowerCase()) {
    'en' => 'English',
    'ar' => 'العربية',
    'fa' => 'فارسی',
    'he' => 'עברית',
    'ur' => 'اردو',
    'es' => 'Español',
    'fr' => 'Français',
    'de' => 'Deutsch',
    'it' => 'Italiano',
    'pt' => 'Português',
    'ru' => 'Русский',
    'zh' => '中文',
    'ja' => '日本語',
    'ko' => '한국어',
    'tr' => 'Türkçe',
    'id' => 'Bahasa Indonesia',
    'vi' => 'Tiếng Việt',
    'th' => 'ไทย',
    _ => tag.toUpperCase(),
  };
}
