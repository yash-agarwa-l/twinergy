import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/alerts_provider.dart';
import '../../../application/settings_provider.dart';
import '../../../domain/entities/alert.dart';
import '../../../domain/entities/failure.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/toast.dart';

/// Acknowledges [alert]. When no name is set yet, asks for it once and saves it in Settings.
/// Returns true when the alert was acknowledged.
Future<bool> acknowledgeAlert(
  BuildContext context,
  WidgetRef ref,
  Alert alert,
) async {
  if (ref.read(settingsProvider).displayName.trim().isEmpty) {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name == null) return false;
    await ref.read(settingsProvider.notifier).setDisplayName(name);
  }
  try {
    await ref.read(alertActionsProvider).acknowledge(alert);
    return true;
  } on Failure catch (failure) {
    if (context.mounted) showToast(context, failure.message);
    return false;
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Who is acknowledging?'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your name is kept with the alert. It is saved in Settings, so you are only asked once.',
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => AppTextField(
            label: 'Your name',
            controller: _controller,
            autofocus: true,
            maxLength: 64,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
        ),
      ],
    ),
    actionsOverflowButtonSpacing: 8,
    actions: [
      QuietButton(label: 'Cancel', onPressed: () => Navigator.pop(context)),
      ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => PrimaryButton(
          label: 'Save and acknowledge',
          onPressed: _controller.text.trim().isEmpty ? null : _submit,
        ),
      ),
    ],
  );
}
