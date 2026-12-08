import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Small uppercase label above a card, with an optional widget on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title.toUpperCase(), style: context.text.label),
        ),
      ),
      ?trailing,
    ],
  );
}
