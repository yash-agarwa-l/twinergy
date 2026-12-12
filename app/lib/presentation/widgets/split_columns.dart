import 'package:flutter/widgets.dart';

import 'breakpoints.dart';

/// Two columns side by side when the page is wide enough; otherwise one column,
/// [left] above [right] with [gap] between them.
class SplitColumns extends StatelessWidget {
  const SplitColumns({
    super.key,
    required this.left,
    required this.right,
    required this.gap,
  });

  final List<Widget> left;
  final List<Widget> right;

  /// Space between the two groups when they stack.
  final Widget gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < Breakpoints.twoColumns) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...left, gap, ...right],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: left,
            ),
          ),
          const SizedBox(width: 32),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: right,
            ),
          ),
        ],
      );
    },
  );
}
