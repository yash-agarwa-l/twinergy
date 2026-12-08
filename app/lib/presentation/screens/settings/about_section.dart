import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';

const appVersion = '0.1.0';

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Twinergy Room Monitor', style: context.text.bodyStrong),
        Text('Version $appVersion', style: context.text.secondary),
        const SizedBox(height: 16),
        Text('What is measured', style: context.text.bodyStrong),
        const SizedBox(height: 4),
        Text(
          'CO2, temperature and humidity in each room, and how many people '
          'pass through its door. The door sensor sees depth only, not faces. '
          'The system stores counts and air values, never who entered, and '
          'nothing is kept per student.',
          style: context.text.body,
        ),
        const SizedBox(height: 16),
        Text('How long it is kept', style: context.text.bodyStrong),
        const SizedBox(height: 4),
        Text(
          'Every reading is kept for 30 days. One-minute summaries are kept '
          'for 1 year. Times are shown in IST.',
          style: context.text.body,
        ),
      ],
    ),
  );
}
