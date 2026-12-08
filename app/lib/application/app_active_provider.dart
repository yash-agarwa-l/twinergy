import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// False while the app is in the background; sockets, polls and timers pause.
final appActiveProvider = NotifierProvider<AppActiveNotifier, bool>(
  AppActiveNotifier.new,
);

class AppActiveNotifier extends Notifier<bool> with WidgetsBindingObserver {
  @override
  bool build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _isActive(WidgetsBinding.instance.lifecycleState);
  }

  @override
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) =>
      state = _isActive(lifecycle);

  bool _isActive(AppLifecycleState? lifecycle) =>
      lifecycle == null ||
      lifecycle == AppLifecycleState.resumed ||
      lifecycle == AppLifecycleState.inactive;
}
