import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';

/// Modal sheet that scrolls and rises above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) {
  final tokens = context.tokens;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: tokens.card,
    constraints: const BoxConstraints(maxWidth: AppSpace.maxWidth),
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: tokens.border),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          4,
          AppSpace.page,
          AppSpace.page + MediaQuery.of(context).padding.bottom,
        ),
        child: builder(context),
      ),
    ),
  );
}
