import 'package:flutter/widgets.dart';

abstract final class Breakpoints {
  /// From this window width the side navigation replaces the bottom bar.
  static const sidebar = 1000.0;

  /// From this content width a page lays its sections out in two columns.
  static const twoColumns = 880.0;

  static bool hasSidebar(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= sidebar;
}
