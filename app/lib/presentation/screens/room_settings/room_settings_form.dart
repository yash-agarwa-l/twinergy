import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/room_actions.dart';
import '../../../domain/entities/failure.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/failure_banner.dart';
import '../../widgets/section_header.dart';
import '../../widgets/toast.dart';
import 'threshold_fields.dart';

/// Edits one room. The controllers are filled once; a live update only replaces a field
/// the person has not touched, so typing is never overwritten.
class RoomSettingsForm extends ConsumerStatefulWidget {
  const RoomSettingsForm({super.key, required this.room});

  final RoomSnapshot room;

  @override
  ConsumerState<RoomSettingsForm> createState() => _RoomSettingsFormState();
}

class _RoomSettingsFormState extends ConsumerState<RoomSettingsForm> {
  late final Map<String, int> _base;
  late final Map<String, TextEditingController> _controllers;
  late final Listenable _any;
  bool _showErrors = false;
  bool _saving = false;
  bool _leave = false;
  Failure? _failure;
  final _failureKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _base = {for (final f in allThresholdFields) f.id: f.read(widget.room)};
    _controllers = {
      for (final f in allThresholdFields)
        f.id: TextEditingController(text: '${_base[f.id]}'),
    };
    _any = Listenable.merge(_controllers.values.toList());
  }

  @override
  void didUpdateWidget(RoomSettingsForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    _adopt(widget.room);
  }

  void _adopt(RoomSnapshot room) {
    for (final f in allThresholdFields) {
      final next = f.read(room);
      final controller = _controllers[f.id]!;
      if (controller.text.trim() == '${_base[f.id]}') {
        controller.text = '$next';
      }
      _base[f.id] = next;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int? _value(String id) => int.tryParse(_controllers[id]!.text.trim());

  bool _changed(String id) => _controllers[id]!.text.trim() != '${_base[id]}';

  bool get _dirty => allThresholdFields.any((f) => _changed(f.id));

  String? _error(ThresholdField f) {
    final v = _value(f.id);
    if (v == null || v < f.min || v > f.max) {
      return 'Enter a whole number from ${formatCount(f.min)} to ${formatCount(f.max)}.';
    }
    if (f.id == 'co2HighPpm') {
      final low = _value('co2ElevatedPpm');
      if (low != null && v <= low) {
        return 'Must be above the elevated level ($low).';
      }
    }
    if (f.id == 'offlineAfterSec') {
      final stale = _value('staleAfterSec');
      if (stale != null && v <= stale) {
        return 'Must be longer than the stale time ($stale s).';
      }
    }
    return null;
  }

  String formatCount(int n) => n >= 1000
      ? '${n ~/ 1000},${(n % 1000).toString().padLeft(3, '0')}'
      : '$n';

  bool get _valid => allThresholdFields.every((f) => _error(f) == null);

  Future<void> _save() async {
    if (!_valid) {
      setState(() => _showErrors = true);
      return;
    }
    final changed = {
      for (final f in allThresholdFields)
        if (_changed(f.id)) f.id: _value(f.id)!,
    };
    if (changed.isEmpty) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      final room = await ref
          .read(roomActionsProvider)
          .updateThresholds(widget.room.id, buildUpdate(changed));
      if (!mounted) return;
      _adopt(room);
      FocusScope.of(context).unfocus();
      showToast(context, 'Settings saved');
    } on Failure catch (failure) {
      if (mounted) _failure = failure;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (_failure != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _failureKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target);
      });
    }
  }

  Future<void> _reset() async {
    final ok = await confirmDialog(
      context,
      title: 'Reset to defaults?',
      message:
          'The thresholds go back to the standard values. Capacity stays as it is. Nothing changes until you save.',
      confirmLabel: 'Reset',
    );
    if (!ok) return;
    for (final f in allThresholdFields) {
      if (f.defaultValue != null) {
        _controllers[f.id]!.text = '${f.defaultValue}';
      }
    }
    setState(() => _showErrors = false);
  }

  Future<void> _confirmLeave(bool didPop) async {
    if (didPop) return;
    final ok = await confirmDialog(
      context,
      title: 'Discard changes?',
      message: 'You have unsaved changes to this room.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
    );
    if (!ok || !mounted) return;
    setState(() => _leave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  bool get _isDefault => allThresholdFields.every(
    (f) => f.defaultValue == null || _value(f.id) == f.defaultValue,
  );

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    return ListenableBuilder(
      listenable: _any,
      builder: (context, _) {
        final dirty = _dirty;
        return PopScope(
          canPop: !dirty || _leave,
          onPopInvokedWithResult: (didPop, _) => _confirmLeave(didPop),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(room.name, style: context.text.roomTitle),
              Text(roomLocation(room), style: context.text.bodyMuted),
              for (final (title, fields) in roomFieldGroups) ...[
                const SizedBox(height: AppSpace.section),
                SectionHeader(title),
                const SizedBox(height: AppSpace.header),
                AppCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < fields.length; i++) ...[
                        if (i > 0) const SizedBox(height: 20),
                        _field(fields[i]),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.section),
              if (_failure != null) ...[
                FailureBanner(key: _failureKey, failure: _failure!),
                const SizedBox(height: 16),
              ],
              PrimaryButton(
                label: 'Save changes',
                icon: SolarIconsOutline.diskette,
                expand: true,
                loading: _saving,
                onPressed: dirty ? _save : null,
              ),
              const SizedBox(height: 12),
              QuietButton(
                label: 'Reset to defaults',
                icon: SolarIconsOutline.restart,
                expand: true,
                onPressed: _isDefault ? null : _reset,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _field(ThresholdField f) {
    final error = _error(f);
    final show = error != null && (_showErrors || _changed(f.id));
    final defaults = f.defaultValue == null
        ? ''
        : ' Default: ${f.defaultValue} ${f.unit}.';
    return AppTextField(
      label: f.label,
      controller: _controllers[f.id]!,
      unit: f.unit,
      help: '${f.help}$defaults',
      errorText: show ? error : null,
      numeric: true,
      maxLength: 6,
      textInputAction: f == allThresholdFields.last
          ? TextInputAction.done
          : TextInputAction.next,
    );
  }
}
