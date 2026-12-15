// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

/// When Waraq looks for a newer version of itself on its own. Which
/// release, its signature and its file are `app_self_update`'s. Pure and
/// tested. (Not the library update — new chapters — which is
/// `features/updates/`.)
library;

/// How often Waraq looks for a new version on its own.
const appUpdateCheckEvery = Duration(hours: 24);

/// Whether the automatic check is due: never checked, or
/// [appUpdateCheckEvery] has passed since [lastCheckMs] (milliseconds since
/// the epoch).
bool appUpdateCheckDue(DateTime now, int lastCheckMs) =>
    lastCheckMs <= 0 ||
    now.difference(DateTime.fromMillisecondsSinceEpoch(lastCheckMs)) >=
        appUpdateCheckEvery;
