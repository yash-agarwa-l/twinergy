import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/settings_provider.dart';
import '../../../domain/entities/failure.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/toast.dart';

class ServerSection extends ConsumerStatefulWidget {
  const ServerSection({super.key});

  @override
  ConsumerState<ServerSection> createState() => _ServerSectionState();
}

class _ServerSectionState extends ConsumerState<ServerSection> {
  late final _controller = TextEditingController(
    text: ref.read(settingsProvider).baseUrl,
  );
  bool _busy = false;
  String? _ok;
  String? _problem;
  bool _canForce = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _ok = null;
    _problem = null;
    _canForce = false;
  });

  /// Returns true when the server answered.
  Future<bool> _test() async {
    final address = _controller.text.trim();
    if (address.isEmpty) {
      setState(() {
        _ok = null;
        _problem = 'Enter the server address.';
      });
      return false;
    }
    setState(() {
      _busy = true;
      _clear();
    });
    try {
      final time = await ref
          .read(settingsProvider.notifier)
          .testConnection(address);
      if (mounted) {
        setState(
          () => _ok = 'Connected. Server clock ${formatIstTimeSeconds(time)}.',
        );
      }
      return true;
    } on Failure catch (failure) {
      if (mounted) setState(() => _problem = failure.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool force = false}) async {
    if (force || await _test()) {
      await ref.read(settingsProvider.notifier).setBaseUrl(_controller.text);
      if (!mounted) return;
      _controller.text = ref.read(settingsProvider).baseUrl;
      setState(() => _canForce = false);
      showToast(context, 'Server address saved');
    } else if (mounted && _problem != 'Enter the server address.') {
      setState(() => _canForce = true);
    }
  }

  Future<void> _reset() async {
    final notifier = ref.read(settingsProvider.notifier);
    await notifier.resetBaseUrl();
    if (!mounted) return;
    _controller.text = ref.read(settingsProvider).baseUrl;
    _clear();
    showToast(context, 'Server address reset');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final saved = ref.watch(settingsProvider.select((s) => s.baseUrl));
    final defaultUrl = ref.read(settingsProvider.notifier).defaultBaseUrl;
    return AppCard(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final dirty = _controller.text.trim() != saved;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(
                label: 'Server address',
                controller: _controller,
                hint: 'http://192.168.1.20:3000',
                help: 'Default: $defaultUrl',
                textInputAction: TextInputAction.done,
                onChanged: (_) => _clear(),
                onSubmitted: (_) => _save(),
              ),
              if (_ok != null || _problem != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _ok != null
                            ? SolarIconsOutline.checkCircle
                            : SolarIconsOutline.dangerCircle,
                        size: 18,
                        color: _ok != null ? tokens.good.fg : tokens.high.fg,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _ok ?? _problem!,
                          style: context.text.body.copyWith(
                            color: _ok != null
                                ? tokens.good.fg
                                : tokens.high.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  QuietButton(
                    label: 'Test connection',
                    icon: SolarIconsOutline.wifiRouter,
                    onPressed: _busy ? null : _test,
                  ),
                  PrimaryButton(
                    label: 'Test and save',
                    loading: _busy,
                    onPressed: dirty ? _save : null,
                  ),
                  if (_canForce)
                    QuietButton(
                      label: 'Save anyway',
                      onPressed: () => _save(force: true),
                    ),
                  if (saved != defaultUrl)
                    QuietButton(
                      label: 'Reset to default',
                      icon: SolarIconsOutline.restart,
                      onPressed: _busy ? null : _reset,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
