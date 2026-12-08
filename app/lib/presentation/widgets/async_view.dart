import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'error_state.dart';
import 'skeleton.dart';

/// Skeleton while loading, retryable error when there is nothing to show,
/// otherwise the data. Old data stays on screen during a refresh or a failed refresh.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.loading,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) {
      return ErrorState.fromError(value.error!, onRetry: onRetry);
    }
    return loading ?? const LoadingSkeleton();
  }
}
