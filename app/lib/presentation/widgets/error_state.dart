import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../domain/entities/failure.dart';
import 'buttons.dart';
import 'empty_state.dart';

/// Message fit for people plus a retry button.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Something went wrong',
  });

  /// Uses the message of a Failure, or a generic one for anything else.
  factory ErrorState.fromError(
    Object error, {
    Key? key,
    VoidCallback? onRetry,
  }) {
    final failure = error is Failure ? error : null;
    return ErrorState(
      key: key,
      title: failure != null && failure.isConnectivity
          ? 'No connection'
          : 'Something went wrong',
      message: failure?.message ?? 'Something unexpected happened. Try again.',
      onRetry: onRetry,
    );
  }

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: SolarIconsOutline.dangerCircle,
    title: title,
    message: message,
    action: onRetry == null
        ? null
        : QuietButton(
            label: 'Try again',
            icon: SolarIconsOutline.refresh,
            onPressed: onRetry,
          ),
  );
}
