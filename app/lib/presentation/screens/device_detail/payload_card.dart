import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/toast.dart';

const _mono = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['Menlo', 'Roboto Mono', 'Courier New'],
  fontSize: 12,
  height: 1.5,
);

class PayloadCard extends StatelessWidget {
  const PayloadCard({super.key, required this.payload});

  final Map<String, dynamic>? payload;

  @override
  Widget build(BuildContext context) {
    final data = payload;
    if (data == null) {
      return AppCard(
        child: Text('No payload received yet.', style: context.text.bodyMuted),
      );
    }
    final text = const JsonEncoder.withIndent('  ').convert(data);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: 'Raw last payload',
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                text,
                style: _mono.copyWith(color: context.tokens.textBody),
              ),
            ),
          ),
          const SizedBox(height: 12),
          QuietButton(
            label: 'Copy',
            icon: SolarIconsOutline.copy,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) showToast(context, 'Payload copied');
            },
          ),
        ],
      ),
    );
  }
}
