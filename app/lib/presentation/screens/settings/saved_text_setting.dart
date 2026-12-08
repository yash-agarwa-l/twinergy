import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../widgets/app_card.dart';
import '../../widgets/app_icon_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/toast.dart';

/// A text setting with a Save button that is on only while the text differs from [value].
/// A [secret] one is hidden until the eye button is pressed.
class SavedTextSetting extends StatefulWidget {
  const SavedTextSetting({
    super.key,
    required this.label,
    required this.value,
    required this.onSave,
    this.help,
    this.hint,
    this.secret = false,
    this.maxLength,
  });

  final String label;
  final String value;
  final Future<void> Function(String value) onSave;
  final String? help;
  final String? hint;
  final bool secret;
  final int? maxLength;

  @override
  State<SavedTextSetting> createState() => _SavedTextSettingState();
}

class _SavedTextSettingState extends State<SavedTextSetting> {
  late final _controller = TextEditingController(text: widget.value);
  bool _revealed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.onSave(_controller.text);
    if (mounted) {
      FocusScope.of(context).unfocus();
      showToast(context, '${widget.label} saved');
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final dirty = _controller.text.trim() != widget.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: widget.label,
              controller: _controller,
              help: widget.help,
              hint: widget.hint,
              maxLength: widget.maxLength,
              obscure: widget.secret && !_revealed,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => dirty ? _save() : null,
              suffix: widget.secret
                  ? AppIconButton(
                      icon: _revealed
                          ? SolarIconsOutline.eyeClosed
                          : SolarIconsOutline.eye,
                      label: _revealed ? 'Hide key' : 'Show key',
                      onPressed: () => setState(() => _revealed = !_revealed),
                    )
                  : null,
            ),
            const SizedBox(height: 12),
            PrimaryButton(label: 'Save', onPressed: dirty ? _save : null),
          ],
        );
      },
    ),
  );
}
