import 'package:flutter/material.dart';

import 'buttons.dart';

/// Returns true only when the person confirms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsOverflowButtonSpacing: 8,
      actions: [
        QuietButton(
          label: cancelLabel,
          onPressed: () => Navigator.pop(context, false),
        ),
        PrimaryButton(
          label: confirmLabel,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
