// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// CupertinoActivityIndicator on iOS, Material CircularProgressIndicator
// elsewhere.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

class AdaptiveProgressIndicator extends StatelessWidget {
  const AdaptiveProgressIndicator({super.key, this.value});

  /// 0..1 for determinate. `null` for indeterminate (default).
  /// Cupertino spinner is always indeterminate; the value is ignored on iOS.
  final double? value;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return const CupertinoActivityIndicator();
    }
    return CircularProgressIndicator(value: value);
  }
}
