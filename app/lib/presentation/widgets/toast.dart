import 'package:flutter/material.dart';

import 'app_bottom_bar.dart';
import 'shell_scope.dart';

/// Short message that clears the bottom bar when the page sits in the shell.
void showToast(BuildContext context, String message) {
  final media = MediaQuery.of(context);
  final lift = ShellScope.isInShell(context)
      ? AppBottomBar.height + media.padding.bottom
      : 0.0;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        margin: EdgeInsets.fromLTRB(24, 0, 24, 16 + lift),
      ),
    );
}
