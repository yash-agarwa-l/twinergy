import 'package:flutter/widgets.dart';

/// Tells pages that the floating bottom bar covers the bottom of the screen.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required super.child});

  static bool isInShell(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>() != null;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
