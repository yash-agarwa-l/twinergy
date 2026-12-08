import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/history_provider.dart';
import '../../../application/room_actions.dart';
import '../../../domain/entities/failure.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/buttons.dart';

class ExportSection extends ConsumerStatefulWidget {
  const ExportSection({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<ExportSection> createState() => _ExportSectionState();
}

class _ExportSectionState extends ConsumerState<ExportSection> {
  bool _busy = false;
  String? _error;

  Future<void> _export() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final selection = ref.read(historySelectionProvider(widget.roomId));
      await ref.read(roomActionsProvider).exportCsv(widget.roomId, selection);
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'The export did not work. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Download readings and events for the range above as CSV, with times in IST.',
          style: context.text.bodyMuted,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            QuietButton(
              label: _busy ? 'Preparing CSV' : 'Export CSV',
              icon: SolarIconsOutline.download,
              onPressed: _busy ? null : _export,
            ),
            if (_busy) ...[
              const SizedBox(width: 12),
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              '$_error',
              style: context.text.body.copyWith(color: tokens.high.fg),
            ),
          ),
        ],
      ],
    );
  }
}
